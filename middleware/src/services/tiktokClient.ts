import type { EventEmitter } from "node:events";
import {
  ControlEvent,
  TikTokLiveConnection,
  WebcastEvent,
} from "tiktok-live-connector";
import type { TikTokConnectionStatus } from "../types.js";
import { QueueManager } from "./queueManager.js";

interface TikTokGiftEventPayload {
  uniqueId?: string;
  nickname?: string;
  profilePictureUrl?: string;
  giftName?: string;
  giftId?: number;
  diamondCount?: number;
  repeatCount?: number;
  repeatEnd?: boolean;
  giftType?: number;
  user?: {
    uniqueId?: string;
    nickname?: string;
    profilePicture?: { url?: string[] };
  };
  giftDetails?: {
    giftName?: string;
    diamondCount?: number;
    giftType?: number;
  };
  extendedGiftInfo?: {
    name?: string;
    diamond_count?: number;
    type?: number;
  };
}

export class TikTokClientService {
  private connection: TikTokLiveConnection | null = null;
  private status: TikTokConnectionStatus = {
    connected: false,
    connecting: false,
    username: null,
    lastError: null,
  };

  constructor(
    private readonly queueManager: QueueManager,
    private readonly onStatusChange: (status: TikTokConnectionStatus) => void
  ) {}

  getStatus(): TikTokConnectionStatus {
    return { ...this.status };
  }

  private setStatus(patch: Partial<TikTokConnectionStatus>): void {
    this.status = { ...this.status, ...patch };
    this.onStatusChange(this.getStatus());
  }

  async connect(rawUsername: string): Promise<TikTokConnectionStatus> {
    const username = rawUsername.trim().replace(/^@+/, "");
    if (!username) {
      throw new Error("TikTok username is required");
    }

    await this.disconnect();

    this.setStatus({
      connected: false,
      connecting: true,
      username,
      lastError: null,
    });

    const conn = new TikTokLiveConnection(username, {
      processInitialData: false,
      enableExtendedGiftInfo: true,
    });
    this.connection = conn;
    const emitter = conn as unknown as EventEmitter;

    emitter.on(WebcastEvent.GIFT, (rawData: unknown) => {
      const data = rawData as TikTokGiftEventPayload;
      const giftType =
        data.giftDetails?.giftType ??
        data.extendedGiftInfo?.type ??
        data.giftType;

      // For streakable gifts (giftType === 1), process only when streak finishes to avoid double counting
      if (giftType === 1 && !data.repeatEnd) {
        return;
      }

      const uniqueId = data.user?.uniqueId || data.uniqueId;
      const nickname = data.user?.nickname || data.nickname;
      const avatarUrl =
        data.user?.profilePicture?.url?.[0] || data.profilePictureUrl;
      const giftName =
        data.giftDetails?.giftName ||
        data.extendedGiftInfo?.name ||
        data.giftName ||
        `gift_${data.giftId ?? 1}`;
      const diamondCost =
        data.giftDetails?.diamondCount ??
        data.extendedGiftInfo?.diamond_count ??
        data.diamondCount ??
        1;

      void this.queueManager.processIncomingGift({
        user: uniqueId || nickname || "viewer",
        displayName: nickname || uniqueId || "viewer",
        avatarUrl,
        gift: giftName,
        giftId: data.giftId,
        count: data.repeatCount || 1,
        diamondCost,
      });
    });

    emitter.on(WebcastEvent.ROOM_USER, (rawData: unknown) => {
      const data = rawData as { viewerCount?: number };
      if (typeof data?.viewerCount === "number") {
        this.setStatus({ viewerCount: data.viewerCount });
      }
    });

    emitter.on(ControlEvent.DISCONNECTED, () => {
      this.setStatus({
        connected: false,
        connecting: false,
      });
    });

    emitter.on(ControlEvent.ERROR, (err: unknown) => {
      const msg = err instanceof Error ? err.message : String(err);
      this.setStatus({ lastError: msg });
    });

    try {
      const state = await conn.connect();
      this.setStatus({
        connected: true,
        connecting: false,
        roomId: state?.roomId ? String(state.roomId) : undefined,
        lastError: null,
      });
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : String(err);
      this.setStatus({
        connected: false,
        connecting: false,
        lastError: msg,
      });
      throw err;
    }

    return this.getStatus();
  }

  async disconnect(): Promise<TikTokConnectionStatus> {
    if (this.connection) {
      try {
        await this.connection.disconnect();
      } catch {
        // Ignore disconnect cleanup error
      }
      this.connection = null;
    }
    this.setStatus({
      connected: false,
      connecting: false,
      roomId: undefined,
      viewerCount: undefined,
    });
    return this.getStatus();
  }
}
