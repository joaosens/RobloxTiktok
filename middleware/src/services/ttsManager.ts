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

const MAX_USERNAME_LEN = 15;
const TTS_TIMEOUT_MS = 3000;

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
}

/**
 * Generates MP3 audio via Edge TTS with a strict timeout; returns null on failure
 * so the OBS overlay seamlessly falls back to browser Web Speech API.
 */
export async function synthesizeTts(text: string): Promise<string | null> {
  if (process.env.TTS_ENABLED === "false") {
    return null;
  }

  const voice = process.env.TTS_VOICE || "pt-BR-AntonioNeural";

  try {
    const mod = (await import("msedge-tts")) as {
      MsEdgeTTS?: new () => {
        setMetadata: (voice: string, format: unknown) => Promise<void>;
        toStream: (input: string) => { audioStream: EdgeTtsStreamChunk } | EdgeTtsStreamChunk;
      };
      OUTPUT_FORMAT?: Record<string, string>;
    };

    if (!mod.MsEdgeTTS || !mod.OUTPUT_FORMAT) {
      return null;
    }

    const tts = new mod.MsEdgeTTS();
    const format =
      mod.OUTPUT_FORMAT.AUDIO_24KHZ_48KBITRATE_MONO_MP3 ??
      "audio-24khz-48kbitrate-mono-mp3";

    const audioBuffer = await Promise.race<Buffer | null>([
      (async () => {
        await tts.setMetadata(voice, format);
        const streamOutput = tts.toStream(text);
        const readable =
          "audioStream" in streamOutput && streamOutput.audioStream
            ? streamOutput.audioStream
            : (streamOutput as EdgeTtsStreamChunk);

        return await new Promise<Buffer | null>((resolve) => {
          const chunks: Buffer[] = [];
          if (!readable || typeof readable.on !== "function") {
            resolve(null);
            return;
          }
          readable.on("data", (chunk: unknown) => {
            if (Buffer.isBuffer(chunk)) {
              chunks.push(chunk);
            } else if (chunk instanceof Uint8Array) {
              chunks.push(Buffer.from(chunk));
            }
          });
          readable.on("end", () => {
            resolve(chunks.length > 0 ? Buffer.concat(chunks) : null);
          });
          readable.on("error", () => resolve(null));
        });
      })(),
      new Promise<null>((resolve) => setTimeout(() => resolve(null), TTS_TIMEOUT_MS)),
    ]);

    if (!audioBuffer || audioBuffer.length === 0) {
      return null;
    }

    return `data:audio/mpeg;base64,${audioBuffer.toString("base64")}`;
  } catch {
    return null;
  }
}
