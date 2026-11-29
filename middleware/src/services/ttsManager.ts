import { ENV } from "../config/env.js";

const PROFANITY_LIST = [
  "porra",
  "caralho",
  "puta",
  "puto",
  "fdp",
  "foda",
  "foder",
  "buceta",
  "piranha",
  "vagabunda",
  "arrombado",
  "arrombada",
  "cuzão",
  "cuzao",
  "merda",
  "bosta",
  "viado",
  "desgraca",
  "desgraça",
  "fuck",
  "shit",
  "bitch",
  "asshole",
  "nigger",
  "nigga",
  "cunt",
];

const MAX_USERNAME_LEN = ENV.TTS_MAX_USERNAME_LEN;
const TTS_TIMEOUT_MS = ENV.TTS_TIMEOUT_MS;
const MAX_TTS_PENDING_QUEUE = ENV.TTS_MAX_QUEUE_SIZE;

/**
 * Strips spam characters and caps usernames at 15 characters (PLAN.md §3).
 */
export function sanitizeUsername(raw: string): string {
  const cleaned = raw
    .replace(/[\u0000-\u001F\u007F]/g, "")
    .replace(/[^\p{L}\p{N}_.\- ]/gu, "")
    .replace(/\s+/g, " ")
    .trim();

  if (!cleaned) {
    return "Anônimo";
  }

  return cleaned.slice(0, MAX_USERNAME_LEN).trim() || "Anônimo";
}

/**
 * Masks PT-BR and EN profanity before TTS synthesis or OBS overlay rendering.
 */
export function filterProfanity(text: string): string {
  let result = text;
  for (const word of PROFANITY_LIST) {
    const escaped = word.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    const regex = new RegExp(`\\b${escaped}\\b`, "gi");
    result = result.replace(regex, "***");
  }
  return result;
}

export const BRAINROT_TTS_NAMES: Record<string, string> = {
  // BEM
  heart_me: "brr brr patapim",
  heart: "brr brr patapim",
  coracao: "brr brr patapim",
  patapim: "brr brr patapim",
  finger_heart: "Trippi_Troppi",
  trippi_troppi: "Trippi_Troppi",
  ice_cream: "tralalero tralala",
  ice_cream_cone: "tralalero tralala",
  sorvete: "tralalero tralala",
  tralalero: "tralalero tralala",
  doughnut: "chimpanzini bananini",
  donut: "chimpanzini bananini",
  rosquinha: "chimpanzini bananini",
  chimpanzini: "chimpanzini bananini",
  universe: "bombardino crocodilo",
  tiktok_universe: "bombardino crocodilo",
  universo: "bombardino crocodilo",
  lion: "bombardino crocodilo",
  leao: "bombardino crocodilo",
  bombardino: "bombardino crocodilo",

  // MAL
  rose: "garamararam",
  rosa: "garamararam",
  ramar: "garamararam",
  gg: "boneca ambalabu",
  good_game: "boneca ambalabu",
  boneca: "boneca ambalabu",
  corgi: "lirili larila",
  lirili: "lirili larila",
  money_gun: "bombombini guzini",
  bombombini: "bombombini guzini",
  galaxy: "tung tung sahur",
  galaxia: "tung tung sahur",
  sahur: "tung tung sahur",
};

export function resolveBrainrotTtsName(giftIdOrName: string): string {
  const normalized = giftIdOrName
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .trim()
    .toLowerCase()
    .replace(/[\s-]+/g, "_");
  return BRAINROT_TTS_NAMES[normalized] ?? "um brainrot";
}

export function buildBrainrotTtsText(
  rawUsername: string,
  giftIdOrName: string
): {
  safeUsername: string;
  brainrotName: string;
  ttsText: string;
} {
  const safeUsername = filterProfanity(sanitizeUsername(rawUsername));
  const brainrotName = resolveBrainrotTtsName(giftIdOrName);
  const rawSentence = `${safeUsername} enviou ${brainrotName}!`;
  return {
    safeUsername,
    brainrotName,
    ttsText: filterProfanity(rawSentence),
  };
}

export function buildSafeTtsText(template: string, rawUsername: string): {
  safeUsername: string;
  ttsText: string;
} {
  const safeUsername = filterProfanity(sanitizeUsername(rawUsername));
  const rawSentence = template.replace("{user}", safeUsername);
  return {
    safeUsername,
    ttsText: filterProfanity(rawSentence),
  };
}

interface EdgeTtsStreamChunk {
  on?: (event: string, cb: (...args: unknown[]) => void) => void;
  removeAllListeners?: () => void;
  destroy?: () => void;
}

interface EdgeTtsInstance {
  setMetadata: (voice: string, format: unknown) => Promise<void>;
  toStream: (input: string) => { audioStream: EdgeTtsStreamChunk } | EdgeTtsStreamChunk;
  close?: () => void;
}

interface EdgeTtsModule {
  MsEdgeTTS?: new () => EdgeTtsInstance;
  OUTPUT_FORMAT?: Record<string, string>;
}

interface PendingTtsJob {
  text: string;
  resolve: (audioBase64: string | null) => void;
}

let cachedEdgeTtsMod: EdgeTtsModule | null | undefined;
const ttsPendingQueue: PendingTtsJob[] = [];
let ttsWorkerRunning = false;

export function getTtsQueueDepth(): number {
  return ttsPendingQueue.length;
}

async function loadEdgeTtsModule(): Promise<EdgeTtsModule | null> {
  if (cachedEdgeTtsMod !== undefined) {
    return cachedEdgeTtsMod;
  }
  try {
    const mod = (await import("msedge-tts")) as EdgeTtsModule;
    if (!mod.MsEdgeTTS || !mod.OUTPUT_FORMAT) {
      cachedEdgeTtsMod = null;
      return null;
    }
    cachedEdgeTtsMod = mod;
    return mod;
  } catch {
    cachedEdgeTtsMod = null;
    return null;
  }
}

async function runSingleSynthesis(text: string): Promise<string | null> {
  const mod = await loadEdgeTtsModule();
  if (!mod?.MsEdgeTTS || !mod.OUTPUT_FORMAT) {
    return null;
  }

  const voice = process.env.TTS_VOICE || ENV.TTS_VOICE;
  const format =
    mod.OUTPUT_FORMAT.AUDIO_24KHZ_48KBITRATE_MONO_MP3 ??
    "audio-24khz-48kbitrate-mono-mp3";

  const audioBuffer = await new Promise<Buffer | null>((resolve) => {
    let settled = false;
    let timer: ReturnType<typeof setTimeout> | undefined;
    let ttsInstance: EdgeTtsInstance | null = null;
    let readable: EdgeTtsStreamChunk | null = null;

    const finish = (result: Buffer | null) => {
      if (settled) return;
      settled = true;

      if (timer !== undefined) {
        clearTimeout(timer);
        timer = undefined;
      }

      if (readable) {
        try {
          readable.removeAllListeners?.();
          readable.destroy?.();
        } catch {
          // Ignore stream cleanup error
        }
        readable = null;
      }

      if (ttsInstance) {
        try {
          ttsInstance.close?.();
        } catch {
          // Ignore client cleanup error
        }
        ttsInstance = null;
      }

      resolve(result);
    };

    timer = setTimeout(() => finish(null), TTS_TIMEOUT_MS);

    void (async () => {
      try {
        const tts = new mod.MsEdgeTTS!();
        ttsInstance = tts;

        await tts.setMetadata(voice, format);
        if (settled) {
          finish(null);
          return;
        }

        const streamOutput = tts.toStream(text);
        const stream =
          streamOutput && "audioStream" in streamOutput && streamOutput.audioStream
            ? streamOutput.audioStream
            : (streamOutput as EdgeTtsStreamChunk);

        if (settled || !stream || typeof stream.on !== "function") {
          finish(null);
          return;
        }

        readable = stream;
        const chunks: Buffer[] = [];

        stream.on("data", (chunk: unknown) => {
          if (settled) return;
          if (Buffer.isBuffer(chunk)) {
            chunks.push(chunk);
          } else if (chunk instanceof Uint8Array) {
            chunks.push(Buffer.from(chunk));
          }
        });

        stream.on("end", () => {
          finish(chunks.length > 0 ? Buffer.concat(chunks) : null);
        });

        stream.on("error", () => {
          finish(null);
        });

        stream.on("close", () => {
          finish(chunks.length > 0 ? Buffer.concat(chunks) : null);
        });
      } catch {
        finish(null);
      }
    })();
  });

  if (!audioBuffer || audioBuffer.length === 0) {
    return null;
  }

  return `data:audio/mpeg;base64,${audioBuffer.toString("base64")}`;
}

async function runTtsWorker(): Promise<void> {
  if (ttsWorkerRunning) return;
  ttsWorkerRunning = true;

  try {
    while (ttsPendingQueue.length > 0) {
      const job = ttsPendingQueue.shift();
      if (!job) continue;

      try {
        const audioBase64 = await runSingleSynthesis(job.text);
        job.resolve(audioBase64);
      } catch {
        job.resolve(null);
      }
    }
  } finally {
    ttsWorkerRunning = false;
    if (ttsPendingQueue.length > 0) {
      void runTtsWorker();
    }
  }
}

/**
 * Generates MP3 audio via Edge TTS through a strict concurrency-1 queue with
 * bounded backlog and deterministic resource cleanup on timeout/error.
 */
export async function synthesizeTts(text: string): Promise<string | null> {
  if (process.env.TTS_ENABLED === "false" || (!process.env.TTS_ENABLED && !ENV.TTS_ENABLED)) {
    return null;
  }

  const trimmed = text.trim();
  if (!trimmed) {
    return null;
  }

  return await new Promise<string | null>((resolve) => {
    if (ttsPendingQueue.length >= MAX_TTS_PENDING_QUEUE) {
      const dropped = ttsPendingQueue.shift();
      dropped?.resolve(null);
    }

    ttsPendingQueue.push({ text: trimmed, resolve });
    void runTtsWorker();
  });
}
