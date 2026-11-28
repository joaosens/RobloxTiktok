import crypto from "node:crypto";
import type {
  GameStateSnapshot,
  IncomingGiftEvent,
  OverlayGiftPayload,
  OverlayWsMessage,
  RobloxAction,
} from "../types.js";
import { resolveGift } from "../config/gifts.js";
import { LeaderboardService } from "./leaderboard.js";
import { buildSafeTtsText, synthesizeTts } from "./ttsManager.js";

type BroadcastFn = (message: OverlayWsMessage) => void;

export interface QueueManagerOptions {
  maxRobloxQueueSize?: number;
  actionTtlMs?: number;
  maxPollBatch?: number;
  maxVipOverlayQueueSize?: number;
  vipTtlMs?: number;
  stepMultiplierHelp?: number;
  stepMultiplierSabotage?: number;
  hpMultiplier?: number;
  cheapGiftMaxComboStack?: number;
}

const DEFAULT_MAX_ROBLOX_QUEUE_SIZE = 100;
const DEFAULT_ACTION_TTL_MS = 30_000;
const DEFAULT_MAX_POLL_BATCH = 20;
const DEFAULT_MAX_VIP_OVERLAY_QUEUE_SIZE = 15;
const DEFAULT_VIP_TTL_MS = 60_000;
const DEFAULT_STEP_MULTIPLIER = 1.0;
const DEFAULT_HP_MULTIPLIER = 1.0;
const DEFAULT_CHEAP_GIFT_MAX_COMBO_STACK = 5;

export class QueueManager {
  private robloxQueue: RobloxAction[] = [];
  private waitingPollers: Array<(actions: RobloxAction[]) => void> = [];
  private vipOverlayQueue: OverlayGiftPayload[] = [];
  private vipRunning = false;

  private readonly maxRobloxQueueSize: number;
  private readonly actionTtlMs: number;
  private readonly maxPollBatch: number;
  private readonly maxVipOverlayQueueSize: number;
  private readonly vipTtlMs: number;
  private readonly stepMultiplierHelp: number;
  private readonly stepMultiplierSabotage: number;
  private readonly hpMultiplier: number;
  private readonly cheapGiftMaxComboStack: number;

  public gameState: GameStateSnapshot = {
    cycle: 1,
    stage: 1,
    totalStages: 5,
    skyName: "Dia",
    progressPct: 0,
    currentBlock: 0,
    totalBlocks: 100,
    hp: 100,
    maxHp: 100,
    timeRemainingSec: 0,
    isNearMiss: false,
    isTimeFrozen: false,
    winner: "none",
    statusText: "Aguardando telemetria do Roblox...",
    updatedAt: Date.now(),
  };

  constructor(
    private readonly leaderboard: LeaderboardService,
    private readonly broadcast: BroadcastFn,
    options: QueueManagerOptions = {}
  ) {
    this.maxRobloxQueueSize = Math.max(
      1,
      options.maxRobloxQueueSize ?? DEFAULT_MAX_ROBLOX_QUEUE_SIZE
    );
    this.actionTtlMs = Math.max(10, options.actionTtlMs ?? DEFAULT_ACTION_TTL_MS);
    this.maxPollBatch = Math.max(1, options.maxPollBatch ?? DEFAULT_MAX_POLL_BATCH);
    this.maxVipOverlayQueueSize = Math.max(
      1,
      options.maxVipOverlayQueueSize ?? DEFAULT_MAX_VIP_OVERLAY_QUEUE_SIZE
    );
    this.vipTtlMs = Math.max(10, options.vipTtlMs ?? DEFAULT_VIP_TTL_MS);
    this.stepMultiplierHelp = Math.max(
      0.05,
      options.stepMultiplierHelp ?? DEFAULT_STEP_MULTIPLIER
    );
    this.stepMultiplierSabotage = Math.max(
      0.05,
      options.stepMultiplierSabotage ?? DEFAULT_STEP_MULTIPLIER
    );
    this.hpMultiplier = Math.max(0.05, options.hpMultiplier ?? DEFAULT_HP_MULTIPLIER);
    this.cheapGiftMaxComboStack = Math.max(
      1,
      Math.floor(options.cheapGiftMaxComboStack ?? DEFAULT_CHEAP_GIFT_MAX_COMBO_STACK)
    );
  }

  private safeBroadcast(message: OverlayWsMessage): void {
    try {
      this.broadcast(message);
    } catch {
      // Never allow WS broadcast errors to crash gift/game-state pipelines
    }
  }

  private evictExpiredRobloxActions(now = Date.now()): void {
    if (this.robloxQueue.length === 0) return;
    this.robloxQueue = this.robloxQueue.filter(
      (item) => now - item.createdAt <= this.actionTtlMs
    );
  }

  private evictExpiredVipItems(now = Date.now()): void {
    if (this.vipOverlayQueue.length === 0) return;
    this.vipOverlayQueue = this.vipOverlayQueue.filter(
      (item) => now - item.timestamp <= this.vipTtlMs
    );
  }

  getQueueDepth(): number {
    this.evictExpiredRobloxActions();
    return this.robloxQueue.length;
  }

  getVipQueueDepth(): number {
    this.evictExpiredVipItems();
    return this.vipOverlayQueue.length;
  }

  enqueueRobloxAction(action: RobloxAction): void {
    this.evictExpiredRobloxActions();

    if (this.robloxQueue.length >= this.maxRobloxQueueSize) {
      const oldestLowIdx = this.robloxQueue.findIndex((item) => item.priority < 10);

      if (action.priority >= 10) {
        if (oldestLowIdx !== -1) {
          this.robloxQueue.splice(oldestLowIdx, 1);
        } else {
          const evictIdx = this.robloxQueue.findIndex(
            (item) => item.action !== "force_cycle"
          );
          this.robloxQueue.splice(evictIdx !== -1 ? evictIdx : 0, 1);
        }
      } else {
        if (oldestLowIdx !== -1) {
          this.robloxQueue.splice(oldestLowIdx, 1);
        } else {
          // Queue is saturated with VIP/admin actions; drop incoming cheap action
          return;
        }
      }
    }

    if (action.priority >= 10) {
      const firstLowPriorityIndex = this.robloxQueue.findIndex(
        (item) => item.priority < 10
      );
      if (firstLowPriorityIndex === -1) {
        this.robloxQueue.push(action);
      } else {
        this.robloxQueue.splice(firstLowPriorityIndex, 0, action);
      }
    } else {
      this.robloxQueue.push(action);
    }

    this.flushWaitingPollers();
  }

  private flushWaitingPollers(): void {
    while (this.robloxQueue.length > 0 && this.waitingPollers.length > 0) {
      const actions = this.robloxQueue.splice(0, this.maxPollBatch);
      const poller = this.waitingPollers.shift();
      poller?.(actions);
    }
  }

  async drainRobloxActions(timeoutMs = 0): Promise<RobloxAction[]> {
    this.evictExpiredRobloxActions();

    if (this.robloxQueue.length > 0) {
      return this.robloxQueue.splice(0, this.maxPollBatch);
    }

    const boundedTimeout = Math.min(5000, Math.max(0, timeoutMs));
    if (boundedTimeout === 0) {
      return [];
    }

    return await new Promise<RobloxAction[]>((resolve) => {
      let settled = false;
      const resolver = (actions: RobloxAction[]) => {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        resolve(actions);
      };

      const timer = setTimeout(() => {
        const idx = this.waitingPollers.indexOf(resolver);
        if (idx >= 0) {
          this.waitingPollers.splice(idx, 1);
        }
        resolver([]);
      }, boundedTimeout);

      this.waitingPollers.push(resolver);
    });
  }

  async processIncomingGift(event: IncomingGiftEvent): Promise<{
    action: RobloxAction;
    overlayPayload: OverlayGiftPayload;
  }> {
    const count = Math.max(1, Math.floor(event.count ?? 1));
    const gift = resolveGift(event.gift, event.diamondCost, event.alignmentOverride);
    const totalCoins = gift.diamondCost * count;
    const { safeUsername, ttsText } = buildSafeTtsText(
      gift.ttsTemplate,
      event.displayName || event.user
    );

    const stepMult =
      gift.alignment === "help"
        ? this.stepMultiplierHelp
        : this.stepMultiplierSabotage;
    const stack =
      gift.tier === "cheap" ? Math.min(count, this.cheapGiftMaxComboStack) : 1;

    const action: RobloxAction = {
      id: crypto.randomUUID(),
      action: gift.action,
      user: safeUsername,
      giftId: gift.id,
      giftLabel: gift.label,
      tier: gift.tier,
      alignment: gift.alignment,
      blocksDelta: Math.round(gift.blocksDelta * stack * stepMult),
      hpDelta: Math.round(gift.hpDelta * stack * this.hpMultiplier),
      timeFreezeMs: gift.timeFreezeMs,
      priority: gift.tier === "expensive" ? 10 : 1,
      count,
      epic: gift.epic,
      createdAt: Date.now(),
    };

    this.enqueueRobloxAction(action);

    const updatedLeaderboard = this.leaderboard.recordGift(
      safeUsername,
      gift.alignment,
      totalCoins,
      count,
      event.avatarUrl
    );
    this.safeBroadcast({ type: "leaderboard_update", payload: updatedLeaderboard });

    const rawTtsText = event.ttsTextOverride?.trim() || ttsText;
    const shouldEmitTts =
      !event.disableTts &&
      (event.forceTts === true || gift.tier === "expensive");

    // Defer TTS synthesis to drainVipOverlay() for VIP items so arrival order is preserved and
    // queued items do not retain Base64 MP3 buffers in RAM.
    const overlayPayload: OverlayGiftPayload = {
      id: action.id,
      user: safeUsername,
      avatarUrl: event.avatarUrl,
      giftId: gift.id,
      giftLabel: gift.label,
      emoji: gift.emoji,
      tier: gift.tier,
      alignment: gift.alignment,
      action: gift.action,
      blocksDelta: action.blocksDelta,
      hpDelta: action.hpDelta,
      coins: totalCoins,
      count,
      timeFreezeMs: gift.timeFreezeMs,
      soundKey: gift.soundKey,
      memeKey: gift.memeKey,
      epic: gift.epic,
      ttsText: shouldEmitTts ? rawTtsText : undefined,
      ttsAudioBase64: null,
      duckTts: true,
      timestamp: Date.now(),
    };

    if (gift.tier === "cheap") {
      if (shouldEmitTts && overlayPayload.ttsText) {
        let ttsAudioBase64: string | null = null;
        try {
          ttsAudioBase64 = await synthesizeTts(overlayPayload.ttsText);
        } catch {
          ttsAudioBase64 = null;
        }
        const cheapWithTts: OverlayGiftPayload = {
          ...overlayPayload,
          ttsAudioBase64,
        };
        this.safeBroadcast({ type: "gift_cheap", payload: cheapWithTts });
        return { action, overlayPayload: cheapWithTts };
      }
      this.safeBroadcast({ type: "gift_cheap", payload: overlayPayload });
    } else {
      this.enqueueVipOverlay(overlayPayload);
    }

    return { action, overlayPayload };
  }

  private enqueueVipOverlay(payload: OverlayGiftPayload): void {
    this.evictExpiredVipItems();

    if (this.vipOverlayQueue.length >= this.maxVipOverlayQueueSize) {
      const nonEpicIdx = this.vipOverlayQueue.findIndex((item) => !item.epic);
      this.vipOverlayQueue.splice(nonEpicIdx !== -1 ? nonEpicIdx : 0, 1);
    }

    this.vipOverlayQueue.push(payload);
    if (!this.vipRunning) {
      this.drainVipOverlay().catch(() => {
        this.vipRunning = false;
      });
    }
  }

  private async drainVipOverlay(): Promise<void> {
    this.vipRunning = true;
    try {
      while (this.vipOverlayQueue.length > 0) {
        const next = this.vipOverlayQueue.shift();
        if (!next) continue;

        if (Date.now() - next.timestamp > this.vipTtlMs) {
          continue;
        }

        try {
          let ttsAudioBase64: string | null = null;
          if (next.ttsText) {
            try {
              ttsAudioBase64 = await synthesizeTts(next.ttsText);
            } catch {
              ttsAudioBase64 = null;
            }
          }

          this.safeBroadcast({
            type: "gift_expensive",
            payload: { ...next, ttsAudioBase64 },
          });
          ttsAudioBase64 = null;

          const holdMs = Math.max(2200, next.timeFreezeMs + 400);
          await new Promise((resolve) => setTimeout(resolve, holdMs));
        } catch {
          // Isolate per-item errors so VIP worker continues processing subsequent items
        }
      }
    } finally {
      this.vipRunning = false;
      if (this.vipOverlayQueue.length > 0) {
        this.drainVipOverlay().catch(() => {
          this.vipRunning = false;
        });
      }
    }
  }

  updateGameState(patch: Partial<GameStateSnapshot>): GameStateSnapshot {
    const prevWinner = this.gameState.winner;
    this.gameState = {
      ...this.gameState,
      ...patch,
      updatedAt: Date.now(),
    };
    this.safeBroadcast({ type: "game_state", payload: this.gameState });

    if (this.gameState.winner !== "none" && this.gameState.winner !== prevWinner) {
      this.safeBroadcast({
        type: "cycle_event",
        payload: {
          event: this.gameState.winner === "chat" ? "chat_victory" : "ia_victory",
          winner: this.gameState.winner,
          cycle: this.gameState.cycle,
          stage: this.gameState.stage,
          soundKey: "victory",
        },
      });
    }

    return this.gameState;
  }

  forceCycle(cycle: 1 | 2, stage = 1): RobloxAction {
    const action: RobloxAction = {
      id: crypto.randomUUID(),
      action: "force_cycle",
      user: "Admin",
      giftId: "admin_cycle",
      giftLabel: `Ciclo ${cycle}`,
      tier: "expensive",
      alignment: "help",
      blocksDelta: 0,
      hpDelta: 0,
      timeFreezeMs: 0,
      priority: 20,
      count: 1,
      targetCycle: cycle,
      targetStage: stage,
      createdAt: Date.now(),
    };
    this.enqueueRobloxAction(action);
    return action;
  }
}
