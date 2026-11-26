import "dotenv/config";
import http from "node:http";
import path from "node:path";
import { fileURLToPath } from "node:url";
import cors from "cors";
import express from "express";
import { WebSocket, WebSocketServer } from "ws";
import { createApiRouter } from "./routes/api.js";
import { LeaderboardService } from "./services/leaderboard.js";
import { QueueManager } from "./services/queueManager.js";
import { TikTokClientService } from "./services/tiktokClient.js";
import type { OverlayWsMessage } from "./types.js";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const PORT = Number(process.env.PORT ?? 3001);
const ASSETS_DIR = path.resolve(__dirname, "../../assets");

const app = express();
app.use(cors({ origin: process.env.CORS_ORIGIN || "*" }));
app.use(express.json({ limit: "1mb" }));
app.use("/assets", express.static(ASSETS_DIR));

const server = http.createServer(app);
const wss = new WebSocketServer({ server, path: "/ws" });

function broadcast(message: OverlayWsMessage): void {
  const serialized = JSON.stringify(message);
  for (const client of wss.clients) {
    if (client.readyState === WebSocket.OPEN) {
      client.send(serialized);
    }
  }
}

const leaderboard = new LeaderboardService();
const queueManager = new QueueManager(leaderboard, broadcast);
const tiktokClient = new TikTokClientService(queueManager, (status) => {
  broadcast({ type: "tiktok_status", payload: status });
});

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

  const autoUser = process.env.TIKTOK_USERNAME?.trim();
  if (autoUser) {
    tiktokClient.connect(autoUser).catch((err) => {
      console.warn(`[TikTok] Auto-connect to @${autoUser} failed:`, err?.message || err);
    });
  }
});
