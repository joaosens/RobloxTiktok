import type { EventEmitter } from "node:events";
import {
  ControlEvent,
  InvalidUniqueIdError,
  TikTokLiveConnection,
  UserOfflineError,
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

export interface TikTokClientOptions {
  baseReconnectDelayMs?: number;
  maxReconnectDelayMs?: number;
  maxReconnectAttempts?: number;
  connectionFactory?: (username: string) => TikTokLiveConnection;
}

const DEFAULT_BASE_RECONNECT_DELAY_MS = 2_000;
const DEFAULT_MAX_RECONNECT_DELAY_MS = 60_000;
const DEFAULT_MAX_RECONNECT_ATTEMPTS = 12;

export class TikTokClientService {
  private connection: TikTokLiveConnection | null = null;
  private manualDisconnect = false;
  private targetUsername: string | null = null;
  private reconnectTimer: ReturnType<typeof setTimeout> | null = null;
  private reconnectAttempt = 0;
  private connectionEpoch = 0;

  private readonly baseReconnectDelayMs: number;
  private readonly maxReconnectDelayMs: number;
  private readonly maxReconnectAttempts: number;
  private readonly connectionFactory: (username: string) => TikTokLiveConnection;

  private status: TikTokConnectionStatus = {
    connected: false,
    connecting: false,
    username: null,
    lastError: null,
  };

  constructor(
    private readonly queueManager: QueueManager,
    private readonly onStatusChange: (status: TikTokConnectionStatus) => void,
    options: TikTokClientOptions = {}
  ) {
    this.baseReconnectDelayMs = Math.max(
      10,
      options.baseReconnectDelayMs ?? DEFAULT_BASE_RECONNECT_DELAY_MS
    );
    this.maxReconnectDelayMs = Math.max(
      this.baseReconnectDelayMs,
      options.maxReconnectDelayMs ?? DEFAULT_MAX_RECONNECT_DELAY_MS
    );
    this.maxReconnectAttempts = Math.max(
      0,
      options.maxReconnectAttempts ?? DEFAULT_MAX_RECONNECT_ATTEMPTS
    );
    this.connectionFactory =
      options.connectionFactory ??
      ((username: string) =>
        new TikTokLiveConnection(username, {
          processInitialData: false,
          enableExtendedGiftInfo: true,
        }));
  }

  getStatus(): TikTokConnectionStatus {
    return { ...this.status };
  }

  private setStatus(patch: Partial<TikTokConnectionStatus>): void {
    this.status = { ...this.status, ...patch };
    this.onStatusChange(this.getStatus());
  }

  private clearReconnectTimer(): void {
    if (this.reconnectTimer !== null) {
      clearTimeout(this.reconnectTimer);
      this.reconnectTimer = null;
    }
  }

  private async cleanupActiveConnection(): Promise<void> {
    const conn = this.connection;
    this.connection = null;
    if (!conn) return;

    try {
      (conn as unknown as EventEmitter).removeAllListeners?.();
    } catch {
      // Ignore listener cleanup errors
    }

    try {
      await conn.disconnect();
    } catch {
      // Ignore disconnect cleanup error
    }
  }

  private isNonRetryableError(err: unknown): boolean {
    if (
      err instanceof InvalidUniqueIdError ||
      err instanceof UserOfflineError
    ) {
      return true;
    }
    const name = err instanceof Error ? err.name : "";
    const msg = err instanceof Error ? err.message : String(err ?? "");
    return (
      name === "InvalidUniqueIdError" ||
      name === "UserOfflineError" ||
      /invalid uniqueid|user is offline|isn't online/i.test(msg)
    );
  }

  private computeBackoffDelayMs(attempt: number): number {
    const exp = Math.min(
      this.maxReconnectDelayMs,
      this.baseReconnectDelayMs * 2 ** attempt
    );
    const jitter = Math.floor(Math.random() * (exp * 0.3));
    return exp + jitter;
  }

  private scheduleReconnect(reason: string): void {
    if (
      this.manualDisconnect ||
      !this.targetUsername ||
      this.reconnectTimer !== null
    ) {
      return;
    }

    if (this.reconnectAttempt >= this.maxReconnectAttempts) {
      this.setStatus({
        connected: false,
        connecting: false,
        lastError: `Limite de reconexões atingido (${this.maxReconnectAttempts}): ${reason}`,
      });
      return;
    }

    const delayMs = this.computeBackoffDelayMs(this.reconnectAttempt);
    this.reconnectAttempt += 1;
    const attemptNumber = this.reconnectAttempt;
    const scheduledEpoch = this.connectionEpoch;
    const username = this.targetUsername;

    const delaySec = (delayMs / 1000).toFixed(1);
    this.setStatus({
      connected: false,
      connecting: true,
      lastError: `Reconectando em ${delaySec}s (tentativa ${attemptNumber}/${this.maxReconnectAttempts}): ${reason}`,
    });

    this.reconnectTimer = setTimeout(() => {
      this.reconnectTimer = null;
      if (this.manualDisconnect || scheduledEpoch !== this.connectionEpoch) {
        return;
      }
      void this.openConnection(username, scheduledEpoch, true).catch(() => {
        // Handled inside openConnection / scheduleReconnect
      });
    }, delayMs);
  }

  async connect(rawUsername: string): Promise<TikTokConnectionStatus> {
    const username = rawUsername.trim().replace(/^@+/, "");
    if (!username) {
      throw new Error("TikTok username is required");
    }

    this.clearReconnectTimer();
    this.connectionEpoch += 1;
    const epoch = this.connectionEpoch;
    await this.cleanupActiveConnection();

    this.manualDisconnect = false;
    this.targetUsername = username;
    this.reconnectAttempt = 0;

    return await this.openConnection(username, epoch, false);
  }

  private async openConnection(
    username: string,
    epoch: number,
    isReconnect: boolean
  ): Promise<TikTokConnectionStatus> {
    if (this.manualDisconnect || epoch !== this.connectionEpoch) {
      return this.getStatus();
    }

    await this.cleanupActiveConnection();

    this.setStatus({
      connected: false,
      connecting: true,
      username,
      lastError: isReconnect ? this.status.lastError : null,
    });

    const conn = this.connectionFactory(username);
    this.connection = conn;
    const emitter = conn as unknown as EventEmitter;

    const isStale = () =>
      this.manualDisconnect || epoch !== this.connectionEpoch;

    emitter.on(WebcastEvent.GIFT, (rawData: unknown) => {
      if (isStale()) return;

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

      this.queueManager
        .processIncomingGift({
          user: uniqueId || nickname || "viewer",
          displayName: nickname || uniqueId || "viewer",
          avatarUrl,
          gift: giftName,
          giftId: data.giftId,
          count: data.repeatCount || 1,
          diamondCost,
        })
        .catch((err) => {
          console.error("[TikTok] Failed to process gift:", err);
        });
    });

    emitter.on(WebcastEvent.ROOM_USER, (rawData: unknown) => {
      if (isStale()) return;
      const data = rawData as { viewerCount?: number };
      if (typeof data?.viewerCount === "number") {
        this.setStatus({ viewerCount: data.viewerCount });
      }
    });

    emitter.on(WebcastEvent.STREAM_END, () => {
      if (isStale()) return;
      this.manualDisconnect = true;
      this.clearReconnectTimer();
      void this.cleanupActiveConnection();
      this.setStatus({
        connected: false,
        connecting: false,
        roomId: undefined,
        viewerCount: undefined,
        lastError: "Live encerrada pelo streamer.",
      });
    });

    emitter.on(ControlEvent.DISCONNECTED, () => {
      if (isStale()) return;
      this.setStatus({
        connected: false,
        connecting: false,
      });
      this.scheduleReconnect("Conexão encerrada");
    });

    emitter.on(ControlEvent.ERROR, (err: unknown) => {
      if (isStale()) return;
      const msg = err instanceof Error ? err.message : String(err);
      this.setStatus({ lastError: msg });

      if (this.isNonRetryableError(err)) {
        this.manualDisconnect = true;
        this.clearReconnectTimer();
        void this.cleanupActiveConnection();
        this.setStatus({
          connected: false,
          connecting: false,
          lastError: msg,
        });
        return;
      }

      if (!this.status.connected) {
        this.scheduleReconnect(msg);
      }
    });

    try {
      const state = await conn.connect();
      if (isStale()) {
        try {
          (conn as unknown as EventEmitter).removeAllListeners?.();
          await conn.disconnect();
        } catch {
          // Ignore stale cleanup error
        }
        return this.getStatus();
      }

      this.reconnectAttempt = 0;
      this.setStatus({
        connected: true,
        connecting: false,
        roomId: state?.roomId ? String(state.roomId) : undefined,
        lastError: null,
      });
    } catch (err: unknown) {
      if (isStale()) {
        return this.getStatus();
      }

      const msg = err instanceof Error ? err.message : String(err);
      if (this.isNonRetryableError(err)) {
        this.manualDisconnect = true;
        this.clearReconnectTimer();
        this.setStatus({
          connected: false,
          connecting: false,
          lastError: msg,
        });
      } else {
        this.setStatus({
          connected: false,
          connecting: false,
          lastError: msg,
        });
        this.scheduleReconnect(msg);
      }

      if (!isReconnect) {
        throw err;
      }
    }

    return this.getStatus();
  }

  async disconnect(): Promise<TikTokConnectionStatus> {
    this.manualDisconnect = true;
    this.targetUsername = null;
    this.reconnectAttempt = 0;
    this.connectionEpoch += 1;
    this.clearReconnectTimer();

    await this.cleanupActiveConnection();

    this.setStatus({
      connected: false,
      connecting: false,
      roomId: undefined,
      viewerCount: undefined,
    });
    return this.getStatus();
  }
}
