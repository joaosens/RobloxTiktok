export type GiftTier = "cheap" | "expensive";
export type GiftAlignment = "sabotage" | "help";

export interface OverlayGiftPayload {
  id: string;
  user: string;
  avatarUrl?: string;
  giftId: string;
  giftLabel: string;
  emoji: string;
  tier: GiftTier;
  alignment: GiftAlignment;
  action: string;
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

export interface GiftCatalogItem {
  id: string;
  label: string;
  diamondCost: number;
  tier: GiftTier;
  alignment: GiftAlignment;
  emoji: string;
  blocksDelta: number;
  hpDelta: number;
}
