import http from "node:http";
import path from "node:path";
import { fileURLToPath } from "node:url";
import cors from "cors";
import express from "express";
import { WebSocket, WebSocketServer } from "ws";
import { ENV } from "./config/env.js";
import { createApiRouter } from "./routes/api.js";
import { LeaderboardService } from "./services/leaderboard.js";
import { startMockGenerator } from "./services/mockGenerator.js";
import { QueueManager } from "./services/queueManager.js";
import { TikTokClientService } from "./services/tiktokClient.js";
import type { OverlayWsMessage } from "./types.js";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const PORT = ENV.PORT;
const ASSETS_DIR = path.resolve(__dirname, "../../assets");

const app = express();
app.use(cors({ origin: ENV.CORS_ORIGIN }));
app.use(express.json({ limit: "1mb" }));
app.use("/assets", express.static(ASSETS_DIR));

const server = http.createServer(app);
const wss = new WebSocketServer({ server, path: ENV.WS_PATH });

function broadcast(message: OverlayWsMessage): void {
  const serialized = JSON.stringify(message);
  for (const client of wss.clients) {
    if (client.readyState === WebSocket.OPEN) {
      client.send(serialized);
    }
  }
}

const leaderboard = new LeaderboardService();
const queueManager = new QueueManager(leaderboard, broadcast, {
  maxRobloxQueueSize: ENV.ROBLOX_MAX_QUEUE_SIZE,
  actionTtlMs: ENV.ROBLOX_ACTION_TTL_MS,
  maxPollBatch: ENV.ROBLOX_MAX_POLL_BATCH,
  maxVipOverlayQueueSize: ENV.VIP_MAX_QUEUE_SIZE,
  vipTtlMs: ENV.VIP_TTL_MS,
  stepMultiplierHelp: ENV.STEP_MULTIPLIER_HELP,
  stepMultiplierSabotage: ENV.STEP_MULTIPLIER_SABOTAGE,
  hpMultiplier: ENV.HP_MULTIPLIER,
  cheapGiftMaxComboStack: ENV.CHEAP_GIFT_MAX_COMBO_STACK,
});
const tiktokClient = new TikTokClientService(
  queueManager,
  (status) => {
    broadcast({ type: "tiktok_status", payload: status });
  },
  {
    baseReconnectDelayMs: ENV.TIKTOK_RECONNECT_BASE_DELAY_MS,
    maxReconnectDelayMs: ENV.TIKTOK_RECONNECT_MAX_DELAY_MS,
    maxReconnectAttempts: ENV.TIKTOK_RECONNECT_MAX_ATTEMPTS,
  }
);

wss.on("connection", (ws) => {
  const initMessage: OverlayWsMessage = {
    type: "init",
    payload: {
      leaderboard: leaderboard.getLeaderboard(),
      gameState: queueManager.gameState,
      tiktokStatus: tiktokClient.getStatus(),
    },
  };
  ws.send(JSON.stringify(initMessage));
});

app.use(
  "/api",
  createApiRouter({
    queueManager,
    leaderboard,
    tiktokClient,
    getWsClientCount: () => wss.clients.size,
    broadcast,
  })
);

server.listen(PORT, () => {
  console.log(`[Middleware] Brainrot Auto-Live listening on http://localhost:${PORT}`);
  console.log(`[Middleware] Serving assets from ${ASSETS_DIR}`);

  const autoUser = ENV.TIKTOK_USERNAME;
  if (autoUser) {
    tiktokClient.connect(autoUser).catch((err) => {
      console.warn(`[TikTok] Auto-connect to @${autoUser} failed:`, err?.message || err);
    });
  }

  if (ENV.ENABLE_MOCK_TEST) {
    startMockGenerator(queueManager);
  }
});
