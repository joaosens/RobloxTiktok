import { ENV } from "../config/env.js";
import { GIFT_CATALOG } from "../config/gifts.js";
import type { QueueManager } from "./queueManager.js";
import { buildBrainrotTtsText } from "./ttsManager.js";

const MOCK_USERNAMES = [
  "LucasBR",
  "AnaLive",
  "Troll_99",
  "MestreXP",
  "GabiTop",
  "KaioPlays",
];

/**
 * Starts an external mock gift generator ("Teste Parasita") when ENABLE_MOCK_TEST is enabled.
 * Injects random catalog gifts into QueueManager and triggers Edge TTS when ENABLE_MOCK_TTS is true.
 */
export function startMockGenerator(queueManager: QueueManager): () => void {
  if (!ENV.ENABLE_MOCK_TEST || GIFT_CATALOG.length === 0) {
    return () => {};
  }

  let stopped = false;
  let inFlight = false;

  console.log(
    `[MockGenerator] Enabled (interval=${ENV.MOCK_TEST_INTERVAL_MS}ms, tts=${ENV.ENABLE_MOCK_TTS})`
  );

  const timer = setInterval(() => {
    if (stopped || inFlight) return;
    inFlight = true;

    const fakeUser =
      MOCK_USERNAMES[Math.floor(Math.random() * MOCK_USERNAMES.length)];
    const gift = GIFT_CATALOG[Math.floor(Math.random() * GIFT_CATALOG.length)];
    const { ttsText: phrase } = buildBrainrotTtsText(fakeUser, gift.id);

    const event = ENV.ENABLE_MOCK_TTS
      ? {
          user: fakeUser,
          displayName: fakeUser,
          gift: gift.id,
          count: 1,
          ttsTextOverride: phrase,
          forceTts: true,
        }
      : {
          user: fakeUser,
          displayName: fakeUser,
          gift: gift.id,
          count: 1,
          disableTts: true,
        };

    queueManager
      .processIncomingGift(event)
      .then(() => {
        console.log(
          `[MockGenerator] Injected gift=${gift.id} user=${fakeUser} tts=${ENV.ENABLE_MOCK_TTS}`
        );
      })
      .catch((err: unknown) => {
        console.warn("[MockGenerator] Failed to inject mock gift:", err);
      })
      .finally(() => {
        inFlight = false;
      });
  }, ENV.MOCK_TEST_INTERVAL_MS);

  return () => {
    stopped = true;
    clearInterval(timer);
  };
}
