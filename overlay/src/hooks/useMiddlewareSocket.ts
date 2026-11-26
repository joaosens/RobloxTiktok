import { useEffect, useRef, useState } from "react";
import type {
  GameStateSnapshot,
  LeaderboardState,
  OverlayGiftPayload,
  TikTokConnectionStatus,
} from "../types";

export const API_BASE =
  import.meta.env.VITE_API_URL || "http://localhost:3001";
const WS_URL =
  import.meta.env.VITE_WS_URL || "ws://localhost:3001/ws";

const DEFAULT_GAME_STATE: GameStateSnapshot = {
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
  statusText: "Aguardando Roblox...",
  updatedAt: Date.now(),
};

const DEFAULT_LEADERBOARD: LeaderboardState = {
  topSaboteurs: [],
  topHelpers: [],
  totalCoins: 0,
  totalGifts: 0,
};

const DEFAULT_TIKTOK: TikTokConnectionStatus = {
  connected: false,
  connecting: false,
  username: null,
};

interface SocketHandlers {
  onCheapGift?: (gift: OverlayGiftPayload) => void;
  onExpensiveGift?: (gift: OverlayGiftPayload) => void;
  onCycleEvent?: (evt: { event: string; winner?: "ia" | "chat"; soundKey: string }) => void;
}

export function useMiddlewareSocket(handlers: SocketHandlers) {
  const [wsConnected, setWsConnected] = useState(false);
  const [gameState, setGameState] = useState<GameStateSnapshot>(DEFAULT_GAME_STATE);
  const [leaderboard, setLeaderboard] = useState<LeaderboardState>(DEFAULT_LEADERBOARD);
  const [tiktokStatus, setTiktokStatus] = useState<TikTokConnectionStatus>(DEFAULT_TIKTOK);
  const [cheapFeed, setCheapFeed] = useState<OverlayGiftPayload[]>([]);
  const [activeTakeover, setActiveTakeover] = useState<OverlayGiftPayload | null>(null);
  const [victoryBanner, setVictoryBanner] = useState<"none" | "ia" | "chat">("none");

  const handlersRef = useRef(handlers);
  handlersRef.current = handlers;

  useEffect(() => {
    let closed = false;
    let reconnectTimer: number | undefined;
    let takeoverTimer: number | undefined;
    let victoryTimer: number | undefined;
    let ws: WebSocket | null = null;

    const connect = () => {
      if (closed) return;
      ws = new WebSocket(WS_URL);

      ws.onopen = () => {
        setWsConnected(true);
      };

      ws.onmessage = (event) => {
        try {
          const msg = JSON.parse(event.data);
          switch (msg.type) {
            case "init":
              if (msg.payload?.leaderboard) setLeaderboard(msg.payload.leaderboard);
              if (msg.payload?.gameState) setGameState(msg.payload.gameState);
              if (msg.payload?.tiktokStatus) setTiktokStatus(msg.payload.tiktokStatus);
              break;

            case "leaderboard_update":
              setLeaderboard(msg.payload);
              break;

            case "game_state":
              setGameState(msg.payload);
              break;

            case "tiktok_status":
              setTiktokStatus(msg.payload);
              break;

            case "gift_cheap": {
              const payload = msg.payload as OverlayGiftPayload;
              setCheapFeed((prev) => [payload, ...prev].slice(0, 6));
              handlersRef.current.onCheapGift?.(payload);
              window.setTimeout(() => {
                setCheapFeed((prev) => prev.filter((item) => item.id !== payload.id));
              }, 3200);
              break;
            }

            case "gift_expensive": {
              const payload = msg.payload as OverlayGiftPayload;
              setActiveTakeover(payload);
              handlersRef.current.onExpensiveGift?.(payload);
              window.clearTimeout(takeoverTimer);
              takeoverTimer = window.setTimeout(() => {
                setActiveTakeover(null);
              }, Math.max(2100, payload.timeFreezeMs || 2000));
              break;
            }

            case "cycle_event": {
              handlersRef.current.onCycleEvent?.(msg.payload);
              if (msg.payload?.winner === "ia" || msg.payload?.winner === "chat") {
                setVictoryBanner(msg.payload.winner);
                window.clearTimeout(victoryTimer);
                victoryTimer = window.setTimeout(() => {
                  setVictoryBanner("none");
                }, 4500);
              }
              break;
            }
          }
        } catch {
          // Ignore malformed WS frame
        }
      };

      ws.onclose = () => {
        setWsConnected(false);
        if (!closed) {
          reconnectTimer = window.setTimeout(connect, 1500);
        }
      };

      ws.onerror = () => {
        ws?.close();
      };
    };

    connect();

    return () => {
      closed = true;
      window.clearTimeout(reconnectTimer);
      window.clearTimeout(takeoverTimer);
      window.clearTimeout(victoryTimer);
      ws?.close();
    };
  }, []);

  return {
    wsConnected,
    gameState,
    leaderboard,
    tiktokStatus,
    cheapFeed,
    activeTakeover,
    victoryBanner,
  };
}
