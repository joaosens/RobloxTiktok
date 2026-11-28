import dotenv from "dotenv";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Load root `.env` first, then optional `middleware/.env` override
const rootEnvPath = path.resolve(__dirname, "../../../.env");
const middlewareEnvPath = path.resolve(__dirname, "../../.env");

if (fs.existsSync(rootEnvPath)) {
  dotenv.config({ path: rootEnvPath });
}
if (fs.existsSync(middlewareEnvPath)) {
  dotenv.config({ path: middlewareEnvPath, override: true });
}

export function parseIntEnv(name: string, fallback: number, min: number, max: number): number {
  const raw = process.env[name];
  if (raw === undefined || raw.trim() === "") {
    return fallback;
  }
  const parsed = Number.parseInt(raw, 10);
  if (!Number.isFinite(parsed)) {
    return fallback;
  }
  return Math.min(max, Math.max(min, parsed));
}

export function parseFloatEnv(name: string, fallback: number, min: number, max: number): number {
  const raw = process.env[name];
  if (raw === undefined || raw.trim() === "") {
    return fallback;
  }
  const parsed = Number.parseFloat(raw);
  if (!Number.isFinite(parsed)) {
    return fallback;
  }
  return Math.min(max, Math.max(min, parsed));
}

export function parseBoolEnv(name: string, fallback: boolean): boolean {
  const raw = process.env[name];
  if (raw === undefined || raw.trim() === "") {
    return fallback;
  }
  const normalized = raw.trim().toLowerCase();
  if (normalized === "true" || normalized === "1" || normalized === "yes") {
    return true;
  }
  if (normalized === "false" || normalized === "0" || normalized === "no") {
    return false;
  }
  return fallback;
}

export function parseStringEnv(name: string, fallback: string): string {
  const raw = process.env[name];
  if (raw === undefined || raw.trim() === "") {
    return fallback;
  }
  return raw.trim();
}

export function parseAudioVolumes(): Record<string, number> {
  const volumes: Record<string, number> = {
    MEMES: parseFloatEnv("VOL_MEMES", 1.0, 0, 2),
    AMBIENT: parseFloatEnv("VOL_AMBIENT", 0.5, 0, 2),
    SFX: parseFloatEnv("VOL_SFX", 0.8, 0, 2),
  };

  for (const [key, raw] of Object.entries(process.env)) {
    if (!key.startsWith("VOL_") || key.length <= 4) continue;
    if (raw === undefined || raw.trim() === "") continue;
    const parsed = Number.parseFloat(raw);
    if (!Number.isFinite(parsed)) continue;
    const normalized = key
      .slice(4)
      .toUpperCase()
      .replace(/[^A-Z0-9]+/g, "_");
    if (normalized) {
      volumes[normalized] = Math.min(2, Math.max(0, parsed));
    }
  }

  return volumes;
}

export const ENV = {
  PORT: parseIntEnv("PORT", 3001, 1, 65535),
  WS_PATH: parseStringEnv("WS_PATH", "/ws"),
  CORS_ORIGIN: parseStringEnv("CORS_ORIGIN", "*"),

  OVERLAY_PORT: parseIntEnv("OVERLAY_PORT", 5173, 1, 65535),
  VITE_API_URL: parseStringEnv("VITE_API_URL", "http://localhost:3001"),
  VITE_WS_URL: parseStringEnv("VITE_WS_URL", "ws://localhost:3001/ws"),

  TIKTOK_USERNAME: parseStringEnv("TIKTOK_USERNAME", ""),
  TIKTOK_RECONNECT_BASE_DELAY_MS: parseIntEnv("TIKTOK_RECONNECT_BASE_DELAY_MS", 2000, 250, 60000),
  TIKTOK_RECONNECT_MAX_DELAY_MS: parseIntEnv("TIKTOK_RECONNECT_MAX_DELAY_MS", 60000, 1000, 300000),
  TIKTOK_RECONNECT_MAX_ATTEMPTS: parseIntEnv("TIKTOK_RECONNECT_MAX_ATTEMPTS", 12, 0, 100),

  ROBLOX_MAX_QUEUE_SIZE: parseIntEnv("ROBLOX_MAX_QUEUE_SIZE", 100, 1, 2000),
  ROBLOX_ACTION_TTL_MS: parseIntEnv("ROBLOX_ACTION_TTL_MS", 30000, 1000, 600000),
  ROBLOX_MAX_POLL_BATCH: parseIntEnv("ROBLOX_MAX_POLL_BATCH", 20, 1, 200),
  VIP_MAX_QUEUE_SIZE: parseIntEnv("VIP_MAX_QUEUE_SIZE", 15, 1, 500),
  VIP_TTL_MS: parseIntEnv("VIP_TTL_MS", 60000, 1000, 600000),

  STEP_MULTIPLIER_HELP: parseFloatEnv("STEP_MULTIPLIER_HELP", 1.0, 0.05, 50),
  STEP_MULTIPLIER_SABOTAGE: parseFloatEnv("STEP_MULTIPLIER_SABOTAGE", 1.0, 0.05, 50),
  HP_MULTIPLIER: parseFloatEnv("HP_MULTIPLIER", 1.0, 0.05, 50),
  CHEAP_GIFT_MAX_COMBO_STACK: parseIntEnv("CHEAP_GIFT_MAX_COMBO_STACK", 5, 1, 100),

  TTS_ENABLED: parseBoolEnv("TTS_ENABLED", true),
  TTS_VOICE: parseStringEnv("TTS_VOICE", "pt-BR-AntonioNeural"),
  TTS_TIMEOUT_MS: parseIntEnv("TTS_TIMEOUT_MS", 3000, 500, 30000),
  TTS_MAX_QUEUE_SIZE: parseIntEnv("TTS_MAX_QUEUE_SIZE", 15, 1, 200),
  TTS_MAX_USERNAME_LEN: parseIntEnv("TTS_MAX_USERNAME_LEN", 15, 3, 64),

  VOL_MEMES: parseFloatEnv("VOL_MEMES", 1.0, 0, 2),
  VOL_AMBIENT: parseFloatEnv("VOL_AMBIENT", 0.5, 0, 2),
  VOL_SFX: parseFloatEnv("VOL_SFX", 0.8, 0, 2),
  VOL_FATALITY: parseFloatEnv("VOL_FATALITY", 1.2, 0, 2),
  VOL_POWERUP: parseFloatEnv("VOL_POWERUP", 1.0, 0, 2),
  AUDIO_VOLUMES: parseAudioVolumes(),

  ENABLE_MOCK_TEST: parseBoolEnv("ENABLE_MOCK_TEST", false),
  ENABLE_MOCK_TTS: parseBoolEnv("ENABLE_MOCK_TTS", false),
  MOCK_TEST_INTERVAL_MS: parseIntEnv("MOCK_TEST_INTERVAL_MS", 5000, 1000, 60000),
} as const;
