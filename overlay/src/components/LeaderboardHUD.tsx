import type { LeaderboardEntry, LeaderboardState } from "../types";

interface Props {
  leaderboard: LeaderboardState;
}

function DonorCard({
  title,
  subtitle,
  accent,
  icon,
  leader,
  emptyLabel,
}: {
  title: string;
  subtitle: string;
  accent: "sabotage" | "help";
  icon: string;
  leader?: LeaderboardEntry;
  emptyLabel: string;
}) {
  const borderClass =
    accent === "sabotage"
      ? "border-rose-500/80 bg-gradient-to-br from-rose-950/90 via-slate-950/85 to-black/90 shadow-[0_0_20px_rgba(244,63,94,0.45)]"
      : "border-emerald-400/80 bg-gradient-to-br from-emerald-950/90 via-slate-950/85 to-black/90 shadow-[0_0_20px_rgba(16,185,129,0.45)]";

  const titleClass =
    accent === "sabotage" ? "text-rose-300" : "text-emerald-300";

  return (
    <div
      className={`flex-1 rounded-2xl border-2 px-3 py-2 backdrop-blur-md text-white ${borderClass}`}
    >
      <div className={`text-[10px] font-black tracking-wider uppercase ${titleClass}`}>
        {icon} {title}
      </div>
      <div className="mt-0.5 text-[10px] font-semibold leading-tight text-white/75">
        {subtitle}
      </div>
      {leader ? (
        <div className="mt-1 flex items-center gap-2">
          {leader.avatarUrl ? (
            <img
              src={leader.avatarUrl}
              alt={leader.username}
              className="h-8 w-8 rounded-full border border-white/40 object-cover"
            />
          ) : (
            <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-white/15 text-xs font-black">
              {leader.username.slice(0, 2).toUpperCase()}
            </div>
          )}
          <div className="min-w-0 flex-1">
            <div className="truncate text-sm font-extrabold leading-tight">
              {leader.username}
            </div>
            <div className="text-[11px] font-bold text-amber-300">
              🪙 {leader.coins.toLocaleString("pt-BR")} coins
            </div>
          </div>
        </div>
      ) : (
        <div className="mt-1.5 text-xs font-semibold text-white/60">
          {emptyLabel}
        </div>
      )}
    </div>
  );
}

export function LeaderboardHUD({ leaderboard }: Props) {
  return (
    <div className="flex w-full gap-2.5 px-3 pt-3">
      <DonorCard
        title="TOP SABOTADOR"
        subtitle="Mande Rosa, GG, Corgi, Money Gun ou Galaxy!"
        accent="sabotage"
        icon="👑"
        leader={leaderboard.topSaboteurs[0]}
        emptyLabel="Aguardando sabotagem..."
      />
      <DonorCard
        title="TOP AJUDANTE"
        subtitle="Mande Heart, Ice Cream, Doughnut ou Universe!"
        accent="help"
        icon="🛡️"
        leader={leaderboard.topHelpers[0]}
        emptyLabel="Aguardando ajuda..."
      />
    </div>
  );
}
