import type { OverlayGiftPayload } from "../types";
import { API_BASE } from "../hooks/useMiddlewareSocket";

interface Props {
  takeover: OverlayGiftPayload | null;
  victoryBanner: "none" | "ia" | "chat";
}

export function TimeFreezeTakeover({ takeover, victoryBanner }: Props) {
  if (victoryBanner !== "none") {
    const chatWon = victoryBanner === "chat";
    return (
      <div className="pointer-events-none absolute inset-0 z-40 flex items-center justify-center bg-black/55 backdrop-blur-xs">
        <div
          className={`animate-shake mx-4 rounded-3xl border-4 px-6 py-6 text-center text-white shadow-2xl ${
            chatWon
              ? "border-amber-300 bg-gradient-to-b from-amber-600/95 to-rose-700/95"
              : "border-cyan-300 bg-gradient-to-b from-indigo-700/95 to-slate-950/95"
          }`}
        >
          <div className="text-5xl">{chatWon ? "🏆💥" : "🤖👑"}</div>
          <div className="mt-2 text-2xl font-black tracking-tight uppercase">
            {chatWon ? "O CHAT DERROTOU A IA!" : "A IA VENCEU O CHAT!"}
          </div>
          <div className="mt-1 text-sm font-bold text-white/90">
            {chatWon
              ? "Reiniciando Caminho aos Céus..."
              : "Sobreviveu 15 minutos! Tentem de novo no Ciclo 1!"}
          </div>
        </div>
      </div>
    );
  }

  if (!takeover) return null;

  const isHelp = takeover.alignment === "help";

  return (
    <div className="pointer-events-none absolute inset-0 z-50 flex flex-col items-center justify-center bg-black/70 backdrop-blur-[2px]">
      <div
        key={takeover.id}
        className={`animate-shake mx-4 w-[88%] max-w-sm rounded-3xl border-4 p-5 text-center text-white shadow-[0_0_55px_rgba(0,0,0,0.9)] ${
          isHelp
            ? "border-emerald-300 bg-gradient-to-b from-emerald-700/95 via-teal-900/95 to-slate-950/95"
            : "border-rose-400 bg-gradient-to-b from-rose-700/95 via-fuchsia-950/95 to-black/95"
        }`}
      >
        <div className="inline-block rounded-full bg-black/45 px-3 py-1 text-[11px] font-black tracking-widest text-amber-300 uppercase">
          ⏸️ TIME FREEZE • 2.0s
        </div>

        <div className="mt-3 flex items-center justify-center">
          {takeover.memeKey ? (
            <div className="relative flex h-24 w-24 items-center justify-center rounded-full border-2 border-white/40 bg-black/35 text-6xl shadow-inner">
              <span>{takeover.emoji}</span>
              <img
                src={`${API_BASE}/assets/memes/${takeover.memeKey}.gif`}
                alt={takeover.giftLabel}
                className="absolute inset-0 h-full w-full rounded-full object-cover"
                onError={(e) => {
                  e.currentTarget.style.display = "none";
                }}
              />
            </div>
          ) : (
            <div className="text-6xl">{takeover.emoji}</div>
          )}
        </div>

        <div className="mt-3 text-xs font-bold tracking-wider text-white/80 uppercase">
          {takeover.giftLabel} • 🪙 {takeover.coins.toLocaleString("pt-BR")}
        </div>
        <div className="mt-0.5 truncate text-2xl font-black text-amber-300">
          {takeover.user}
        </div>

        <div
          className={`mt-3 rounded-xl px-3 py-2 text-base font-black uppercase ${
            isHelp ? "bg-emerald-500/30 text-emerald-200" : "bg-rose-500/35 text-rose-100"
          }`}
        >
          {takeover.action === "spawn_boss_tuntun"
            ? `☄️ TUNTUN SAHUR! (${takeover.blocksDelta} BLOCOS)`
            : `👼 IMPULSO ANGELICAL! (+${takeover.blocksDelta} BLOCOS)`}
        </div>
      </div>
    </div>
  );
}
