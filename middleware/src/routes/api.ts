import { Router, type Request, type Response } from "express";
import { ENV } from "../config/env.js";
import { GIFT_CATALOG } from "../config/gifts.js";
import type { LeaderboardService } from "../services/leaderboard.js";
import type { QueueManager } from "../services/queueManager.js";
import type { TikTokClientService } from "../services/tiktokClient.js";
import type { GiftAlignment, OverlayWsMessage } from "../types.js";

export interface ApiDeps {
  queueManager: QueueManager;
  leaderboard: LeaderboardService;
  tiktokClient: TikTokClientService;
  getWsClientCount: () => number;
  broadcast: (msg: OverlayWsMessage) => void;
}

export function createApiRouter(deps: ApiDeps): Router {
  const router = Router();

  router.get("/health", (_req: Request, res: Response) => {
    res.json({
      ok: true,
      uptimeSec: Math.round(process.uptime()),
      queueDepth: deps.queueManager.getQueueDepth(),
      wsClients: deps.getWsClientCount(),
      tiktok: deps.tiktokClient.getStatus(),
      gameState: deps.queueManager.gameState,
    });
  });

  router.get("/gifts", (_req: Request, res: Response) => {
    res.json({ gifts: GIFT_CATALOG });
  });

  router.get("/roblox/poll", async (req: Request, res: Response) => {
    const rawTimeout = Number(req.query.timeout ?? 0);
    const timeoutMs = Number.isFinite(rawTimeout) ? rawTimeout : 0;
    const actions = await deps.queueManager.drainRobloxActions(timeoutMs);
    res.json({
      actions,
      volumes: ENV.AUDIO_VOLUMES,
      serverTime: Date.now(),
    });
  });

  router.post("/roblox/state", (req: Request, res: Response) => {
    const body = req.body ?? {};
    const snapshot = deps.queueManager.updateGameState({
      cycle: body.cycle === 2 ? 2 : 1,
      stage: typeof body.stage === "number" ? body.stage : deps.queueManager.gameState.stage,
      totalStages:
        typeof body.totalStages === "number"
          ? body.totalStages
          : deps.queueManager.gameState.totalStages,
      skyName:
        typeof body.skyName === "string"
          ? body.skyName
          : deps.queueManager.gameState.skyName,
      progressPct:
        typeof body.progressPct === "number" ? body.progressPct : 0,
      currentBlock:
        typeof body.currentBlock === "number" ? body.currentBlock : 0,
      totalBlocks:
        typeof body.totalBlocks === "number" ? body.totalBlocks : 100,
      hp: typeof body.hp === "number" ? body.hp : 100,
      maxHp: typeof body.maxHp === "number" ? body.maxHp : 100,
      timeRemainingSec:
        typeof body.timeRemainingSec === "number" ? body.timeRemainingSec : 0,
      isNearMiss: Boolean(body.isNearMiss),
      isTimeFrozen: Boolean(body.isTimeFrozen),
      winner:
        body.winner === "ia" || body.winner === "chat" ? body.winner : "none",
      statusText:
        typeof body.statusText === "string" ? body.statusText : "",
    });
    res.json({ ok: true, gameState: snapshot });
  });

  router.post("/simulate/gift", async (req: Request, res: Response) => {
    const body = req.body ?? {};
    const user = typeof body.user === "string" && body.user.trim() ? body.user : "JoaoViewer";
    const gift = typeof body.gift === "string" && body.gift.trim() ? body.gift : "rose";
    const count = typeof body.count === "number" ? body.count : 1;
    const diamondCost = typeof body.diamondCost === "number" ? body.diamondCost : undefined;
    const alignmentOverride: GiftAlignment | undefined =
      body.alignment === "help" || body.alignment === "sabotage"
        ? body.alignment
        : undefined;

    const result = await deps.queueManager.processIncomingGift({
      user,
      displayName: user,
      avatarUrl: typeof body.avatarUrl === "string" ? body.avatarUrl : undefined,
      gift,
      count,
      diamondCost,
      alignmentOverride,
    });

    res.json({ ok: true, ...result });
  });

  router.post("/simulate/cycle", (req: Request, res: Response) => {
    const body = req.body ?? {};
    const cycle: 1 | 2 = body.cycle === 2 ? 2 : 1;
    const stage = typeof body.stage === "number" ? Math.max(1, Math.min(5, body.stage)) : 1;
    const action = deps.queueManager.forceCycle(cycle, stage);
    res.json({ ok: true, action });
  });

  router.get("/leaderboard", (_req: Request, res: Response) => {
    res.json(deps.leaderboard.getLeaderboard());
  });

  router.post("/leaderboard/reset", (_req: Request, res: Response) => {
    const reset = deps.leaderboard.resetSession();
    deps.broadcast({ type: "leaderboard_update", payload: reset });
    res.json({ ok: true, leaderboard: reset });
  });

  router.post("/tiktok/connect", async (req: Request, res: Response) => {
    const username = typeof req.body?.username === "string" ? req.body.username : "";
    try {
      const status = await deps.tiktokClient.connect(username);
      res.json({ ok: true, status });
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : String(err);
      res.status(400).json({ ok: false, error: message, status: deps.tiktokClient.getStatus() });
    }
  });

  router.post("/tiktok/disconnect", async (_req: Request, res: Response) => {
    const status = await deps.tiktokClient.disconnect();
    res.json({ ok: true, status });
  });

  return router;
}
