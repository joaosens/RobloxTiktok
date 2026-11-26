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

export class QueueManager {
  private robloxQueue: RobloxAction[] = [];
  private waitingPollers: Array<(actions: RobloxAction[]) => void> = [];
  private vipOverlayQueue: OverlayGiftPayload[] = [];
  private vipRunning = false;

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
    private readonly broadcast: BroadcastFn
  ) {}

  getQueueDepth(): number {
    return this.robloxQueue.length;
  }

  enqueueRobloxAction(action: RobloxAction): void {
    if (action.priority >= 10) {
      const firstLowPriorityIndex = this.robloxQueue.findIndex((item) => item.priority < 10);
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
    if (this.robloxQueue.length === 0 || this.waitingPollers.length === 0) {
      return;
    }
    const actions = this.robloxQueue.splice(0, this.robloxQueue.length);
    const poller = this.waitingPollers.shift();
    poller?.(actions);
  }

  async drainRobloxActions(timeoutMs = 0): Promise<RobloxAction[]> {
    if (this.robloxQueue.length > 0) {
      return this.robloxQueue.splice(0, this.robloxQueue.length);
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

    const action: RobloxAction = {
      id: crypto.randomUUID(),
      action: gift.action,
      user: safeUsername,
      giftId: gift.id,
      giftLabel: gift.label,
      tier: gift.tier,
      alignment: gift.alignment,
      blocksDelta: gift.blocksDelta * (gift.tier === "cheap" ? Math.min(count, 5) : 1),
      hpDelta: gift.hpDelta * (gift.tier === "cheap" ? Math.min(count, 5) : 1),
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
    this.broadcast({ type: "leaderboard_update", payload: updatedLeaderboard });

    // Generate TTS for expensive gifts (or optionally cheap gifts when requested)
    const ttsAudioBase64 =
      gift.tier === "expensive" ? await synthesizeTts(ttsText) : null;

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
      ttsText: gift.tier === "expensive" ? ttsText : undefined,
      ttsAudioBase64,
      duckTts: true,
      timestamp: Date.now(),
    };

    if (gift.tier === "cheap") {
      this.broadcast({ type: "gift_cheap", payload: overlayPayload });
    } else {
      this.enqueueVipOverlay(overlayPayload);
    }

    return { action, overlayPayload };
  }

  private enqueueVipOverlay(payload: OverlayGiftPayload): void {
    this.vipOverlayQueue.push(payload);
    if (!this.vipRunning) {
      void this.drainVipOverlay();
    }
  }

  private async drainVipOverlay(): Promise<void> {
    this.vipRunning = true;
    try {
      while (this.vipOverlayQueue.length > 0) {
        const next = this.vipOverlayQueue.shift();
        if (!next) continue;
        this.broadcast({ type: "gift_expensive", payload: next });
        const holdMs = Math.max(2200, next.timeFreezeMs + 400);
        await new Promise((resolve) => setTimeout(resolve, holdMs));
      }
    } finally {
      this.vipRunning = false;
    }
  }

  updateGameState(patch: Partial<GameStateSnapshot>): GameStateSnapshot {
    const prevWinner = this.gameState.winner;
    this.gameState = {
      ...this.gameState,
      ...patch,
      updatedAt: Date.now(),
    };
    this.broadcast({ type: "game_state", payload: this.gameState });

    if (this.gameState.winner !== "none" && this.gameState.winner !== prevWinner) {
      this.broadcast({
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
