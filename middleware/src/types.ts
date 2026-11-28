export type GiftTier = "cheap" | "expensive";
export type GiftAlignment = "sabotage" | "help";

export type RobloxActionType =
  | "push_back"
  | "push_forward"
  | "mini_slap"
  | "mini_bomb"
  | "mini_heal"
  | "spawn_minibot"
  | "spawn_boss_tuntun"
  | "angel_boost"
  | "force_cycle";

export interface GiftDefinition {
  id: string;
  label: string;
  aliases: string[];
  diamondCost: number;
  tier: GiftTier;
  alignment: GiftAlignment;
  action: RobloxActionType;
  blocksDelta: number;
  hpDelta: number;
  timeFreezeMs: number;
  soundKey: string;
  memeKey?: string;
  emoji: string;
  epic?: boolean;
  ttsTemplate: string;
}

export interface IncomingGiftEvent {
  user: string;
  displayName?: string;
  avatarUrl?: string;
  gift: string;
  giftId?: number;
  count?: number;
  diamondCost?: number;
  alignmentOverride?: GiftAlignment;
  ttsTextOverride?: string;
  forceTts?: boolean;
  disableTts?: boolean;
}

export interface RobloxAction {
  id: string;
  action: RobloxActionType;
  user: string;
  giftId: string;
  giftLabel: string;
  tier: GiftTier;
  alignment: GiftAlignment;
  blocksDelta: number;
  hpDelta: number;
  timeFreezeMs: number;
  priority: number;
  count: number;
  epic?: boolean;
  targetCycle?: 1 | 2;
  targetStage?: number;
  createdAt: number;
}

export interface OverlayGiftPayload {
  id: string;
  user: string;
  avatarUrl?: string;
  giftId: string;
  giftLabel: string;
  emoji: string;
  tier: GiftTier;
  alignment: GiftAlignment;
  action: RobloxActionType;
  blocksDelta: number;
  hpDelta: number;
  coins: number;
  count: number;
  timeFreezeMs: number;
  soundKey: string;
  memeKey?: string;
  epic?: boolean;
  ttsText?: string;
  ttsAudioBase64?: string | null;
  duckTts: boolean;
  timestamp: number;
}

export interface GameStateSnapshot {
  cycle: 1 | 2;
  stage: number;
  totalStages: number;
  skyName: string;
  progressPct: number;
  currentBlock: number;
  totalBlocks: number;
  hp: number;
  maxHp: number;
  timeRemainingSec: number;
  isNearMiss: boolean;
  isTimeFrozen: boolean;
  winner: "none" | "ia" | "chat";
  statusText: string;
  updatedAt: number;
}

export interface LeaderboardEntry {
  username: string;
  avatarUrl?: string;
  coins: number;
  giftsCount: number;
}

export interface LeaderboardState {
  topSaboteurs: LeaderboardEntry[];
  topHelpers: LeaderboardEntry[];
  totalCoins: number;
  totalGifts: number;
}

export interface TikTokConnectionStatus {
  connected: boolean;
  connecting: boolean;
  username: string | null;
  roomId?: string;
  viewerCount?: number;
  lastError?: string | null;
}

export type OverlayWsMessage =
  | {
      type: "init";
      payload: {
        leaderboard: LeaderboardState;
        gameState: GameStateSnapshot;
        tiktokStatus: TikTokConnectionStatus;
      };
    }
  | { type: "gift_cheap"; payload: OverlayGiftPayload }
  | { type: "gift_expensive"; payload: OverlayGiftPayload }
  | { type: "leaderboard_update"; payload: LeaderboardState }
  | { type: "game_state"; payload: GameStateSnapshot }
  | { type: "tiktok_status"; payload: TikTokConnectionStatus }
  | {
      type: "cycle_event";
      payload: {
        event: string;
        winner?: "ia" | "chat";
        cycle: 1 | 2;
        stage: number;
        soundKey: string;
      };
    };
