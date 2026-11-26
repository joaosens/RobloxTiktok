import { useCallback, useRef, useState } from "react";
import type { OverlayGiftPayload } from "../types";
import { API_BASE } from "./useMiddlewareSocket";

interface TtsQueueItem {
  text: string;
  audioBase64?: string | null;
}

export function useAudioManager() {
  const [audioUnlocked, setAudioUnlocked] = useState(true);
  const audioCtxRef = useRef<AudioContext | null>(null);
  const activeMemesRef = useRef(0);
  const currentTtsAudioRef = useRef<HTMLAudioElement | null>(null);
  const ttsQueueRef = useRef<TtsQueueItem[]>([]);
  const ttsBusyRef = useRef(false);

  const ensureAudioContext = useCallback(() => {
    if (!audioCtxRef.current && typeof window !== "undefined") {
      const Ctx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      if (Ctx) {
        audioCtxRef.current = new Ctx();
      }
    }
    if (audioCtxRef.current?.state === "suspended") {
      audioCtxRef.current.resume().catch(() => setAudioUnlocked(false));
    }
    return audioCtxRef.current;
  }, []);

  const unlockAudio = useCallback(() => {
    const ctx = ensureAudioContext();
    if (ctx && ctx.state === "suspended") {
      ctx.resume().then(() => setAudioUnlocked(true)).catch(() => {});
    } else {
      setAudioUnlocked(true);
    }
  }, [ensureAudioContext]);

  const applyDucking = useCallback(() => {
    const ducked = activeMemesRef.current > 0;
    if (currentTtsAudioRef.current) {
      currentTtsAudioRef.current.volume = ducked ? 0.15 : 1.0;
    }
  }, []);

  const playSynthSfx = useCallback(
    (soundKey: string) => {
      const ctx = ensureAudioContext();
      if (!ctx) return;

      const now = ctx.currentTime;
      const playTone = (
        freqStart: number,
        freqEnd: number,
        duration: number,
        type: OscillatorType,
        gainVal: number,
        delay = 0
      ) => {
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = type;
        osc.frequency.setValueAtTime(freqStart, now + delay);
        osc.frequency.exponentialRampToValueAtTime(Math.max(20, freqEnd), now + delay + duration);
        gain.gain.setValueAtTime(gainVal, now + delay);
        gain.gain.exponentialRampToValueAtTime(0.001, now + delay + duration);
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(now + delay);
        osc.stop(now + delay + duration);
      };

      activeMemesRef.current += 1;
      applyDucking();

      let releaseMs = 250;
      if (soundKey === "pop") {
        playTone(540, 980, 0.11, "sine", 0.22);
        releaseMs = 150;
      } else if (soundKey === "minibot") {
        playTone(320, 120, 0.25, "sawtooth", 0.18);
        releaseMs = 280;
      } else if (soundKey === "tuntun" || soundKey === "lion") {
        playTone(130, 38, 0.85, "sawtooth", 0.35);
        playTone(440, 220, 0.45, "square", 0.15, 0.05);
        releaseMs = 950;
      } else if (soundKey === "angel") {
        playTone(523.25, 1046.5, 0.55, "triangle", 0.22);
        playTone(659.25, 1318.5, 0.55, "sine", 0.18, 0.12);
        releaseMs = 700;
      } else if (soundKey === "victory") {
        playTone(523.25, 523.25, 0.18, "triangle", 0.24, 0);
        playTone(659.25, 659.25, 0.18, "triangle", 0.24, 0.16);
        playTone(783.99, 1046.5, 0.45, "triangle", 0.26, 0.32);
        releaseMs = 850;
      }

      window.setTimeout(() => {
        activeMemesRef.current = Math.max(0, activeMemesRef.current - 1);
        applyDucking();
      }, releaseMs);
    },
    [applyDucking, ensureAudioContext]
  );

  const playMemeSfx = useCallback(
    (soundKey: string) => {
      const url = `${API_BASE}/assets/sounds/${encodeURIComponent(soundKey)}.mp3`;
      const audio = new Audio(url);
      audio.volume = 0.9;

      let settled = false;
      const cleanup = () => {
        if (settled) return;
        settled = true;
        activeMemesRef.current = Math.max(0, activeMemesRef.current - 1);
        applyDucking();
      };

      audio.onplaying = () => {
        activeMemesRef.current += 1;
        applyDucking();
      };
      audio.onended = cleanup;
      audio.onerror = () => {
        if (!settled) {
          settled = true;
          playSynthSfx(soundKey);
        }
      };

      audio.play().catch(() => {
        if (!settled) {
          settled = true;
          playSynthSfx(soundKey);
        }
      });
    },
    [applyDucking, playSynthSfx]
  );

  const drainTtsQueue = useCallback(async () => {
    if (ttsBusyRef.current) return;
    ttsBusyRef.current = true;
    try {
      while (ttsQueueRef.current.length > 0) {
        const next = ttsQueueRef.current.shift();
        if (!next) continue;

        if (next.audioBase64) {
          await new Promise<void>((resolve) => {
            const audio = new Audio(next.audioBase64!);
            currentTtsAudioRef.current = audio;
            audio.volume = activeMemesRef.current > 0 ? 0.15 : 1.0;
            audio.onended = () => {
              currentTtsAudioRef.current = null;
              resolve();
            };
            audio.onerror = () => {
              currentTtsAudioRef.current = null;
              resolve();
            };
            audio.play().catch(() => {
              currentTtsAudioRef.current = null;
              resolve();
            });
          });
        } else if (typeof window !== "undefined" && "speechSynthesis" in window) {
          await new Promise<void>((resolve) => {
            const utter = new SpeechSynthesisUtterance(next.text);
            utter.lang = "pt-BR";
            utter.rate = 1.08;
            utter.volume = activeMemesRef.current > 0 ? 0.25 : 0.95;
            utter.onend = () => resolve();
            utter.onerror = () => resolve();
            window.speechSynthesis.speak(utter);
          });
        }
      }
    } finally {
      ttsBusyRef.current = false;
    }
  }, []);

  const handleGiftAudio = useCallback(
    (gift: OverlayGiftPayload) => {
      playMemeSfx(gift.soundKey);
      if (gift.ttsText) {
        ttsQueueRef.current.push({
          text: gift.ttsText,
          audioBase64: gift.ttsAudioBase64,
        });
        void drainTtsQueue();
      }
    },
    [drainTtsQueue, playMemeSfx]
  );

  return {
    audioUnlocked,
    unlockAudio,
    playMemeSfx,
    handleGiftAudio,
  };
}
