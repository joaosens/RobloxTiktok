import type { GameStateSnapshot } from "../types";

interface Props {
  gameState: GameStateSnapshot;
}

function formatTime(sec: number): string {
  const safe = Math.max(0, Math.floor(sec));
  const m = Math.floor(safe / 60);
  const s = safe % 60;
  return `${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}`;
}

export function CycleStatusBar({ gameState }: Props) {
  const isCycle1 = gameState.cycle === 1;
  const pct = isCycle1
    ? Math.max(0, Math.min(100, gameState.progressPct))
    : Math.max(0, Math.min(100, (gameState.hp / Math.max(1, gameState.maxHp)) * 100));

  return (
    <div className="mx-3 mt-2 flex flex-col gap-1.5">
      <div className="rounded-2xl border border-white/25 bg-slate-950/85 px-3.5 py-2.5 text-white backdrop-blur-md shadow-xl">
        <div className="flex items-center justify-between text-xs font-black tracking-wide uppercase">
          {isCycle1 ? (
            <>
              <span className="text-sky-300">
                ☁️ CAMINHO AOS CÉUS — FASE {gameState.stage}/{gameState.totalStages}
              </span>
              <span className="rounded-full bg-white/15 px-2 py-0.5 text-[11px] text-amber-300">
                {gameState.skyName}
              </span>
            </>
          ) : (
            <>
              <span className="text-rose-400">
                ⚔️ TENTE ME DERROTAR (BOSS RUSH)
              </span>
              <span className="rounded-full bg-rose-500/25 px-2 py-0.5 text-[11px] text-rose-200">
                ⏱️ {formatTime(gameState.timeRemainingSec)}
              </span>
            </>
          )}
        </div>

        <div className="mt-2 h-3.5 w-full overflow-hidden rounded-full bg-white/15 p-0.5">
          <div
            className={`h-full rounded-full transition-all duration-300 ${
              isCycle1
                ? "bg-gradient-to-r from-cyan-400 via-sky-400 to-amber-300"
                : pct <= 20
                  ? "bg-gradient-to-r from-red-600 to-amber-400"
                  : "bg-gradient-to-r from-emerald-500 to-lime-300"
            }`}
            style={{ width: `${pct}%` }}
          />
        </div>

        <div className="mt-1 flex items-center justify-between text-[11px] font-bold text-white/80">
          {isCycle1 ? (
            <>
              <span>Bloco {gameState.currentBlock}/{gameState.totalBlocks}</span>
              <span>{Math.round(pct)}% até o Céu</span>
            </>
          ) : (
            <>
              <span>HP da IA: {Math.round(gameState.hp)}/{gameState.maxHp}</span>
              <span>{Math.round(pct)}%</span>
            </>
          )}
        </div>
      </div>

      {gameState.isNearMiss && (
        <div className="animate-urgent rounded-xl border-2 border-yellow-300 bg-gradient-to-r from-red-600/95 via-orange-600/95 to-red-600/95 px-3 py-1.5 text-center text-xs font-black tracking-wider text-white uppercase">
          {isCycle1
            ? "⚠️ QUASE LÁ!! MANDE SABOTAGEM AGORA!"
            : "🔥 1% DE HP!! MANDE CURA OU BOMBA FINAL!"}
        </div>
      )}
    </div>
  );
}
