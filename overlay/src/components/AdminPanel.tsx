import { useEffect, useState } from "react";
import { API_BASE } from "../hooks/useMiddlewareSocket";
import type {
  GameStateSnapshot,
  GiftCatalogItem,
  LeaderboardState,
  TikTokConnectionStatus,
} from "../types";

interface Props {
  wsConnected: boolean;
  gameState: GameStateSnapshot;
  leaderboard: LeaderboardState;
  tiktokStatus: TikTokConnectionStatus;
  onUnlockAudio: () => void;
}

export function AdminPanel({
  wsConnected,
  gameState,
  leaderboard,
  tiktokStatus,
  onUnlockAudio,
}: Props) {
  const [gifts, setGifts] = useState<GiftCatalogItem[]>([]);
  const [tiktokUser, setTiktokUser] = useState("");
  const [simUser, setSimUser] = useState("JoaoStreamer");
  const [simCount, setSimCount] = useState(1);
  const [feedback, setFeedback] = useState<string>("");

  useEffect(() => {
    fetch(`${API_BASE}/api/gifts`)
      .then((r) => r.json())
      .then((data) => setGifts(data.gifts || []))
      .catch(() => {});
  }, []);

  const postJson = async (path: string, body?: object) => {
    onUnlockAudio();
    const res = await fetch(`${API_BASE}${path}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: body ? JSON.stringify(body) : undefined,
    });
    return await res.json();
  };

  const handleConnect = async (e: React.FormEvent) => {
    e.preventDefault();
    setFeedback("Conectando ao TikTok Live...");
    try {
      const data = await postJson("/api/tiktok/connect", { username: tiktokUser });
      setFeedback(data.ok ? `Conectado em @${data.status.username}` : `Erro: ${data.error}`);
    } catch (err) {
      setFeedback(`Falha: ${String(err)}`);
    }
  };

  const handleDisconnect = async () => {
    await postJson("/api/tiktok/disconnect");
    setFeedback("Desconectado do TikTok Live.");
  };

  const handleSimulateGift = async (giftId: string) => {
    const res = await postJson("/api/simulate/gift", {
      user: simUser,
      gift: giftId,
      count: simCount,
    });
    setFeedback(
      `Presente simulado: ${res.overlayPayload?.giftLabel} por ${res.overlayPayload?.user}`
    );
  };

  const handleForceCycle = async (cycle: 1 | 2, stage = 1) => {
    await postJson("/api/simulate/cycle", { cycle, stage });
    setFeedback(`Comando enviado ao Roblox: Ciclo ${cycle}${cycle === 1 ? ` Fase ${stage}` : ""}`);
  };

  const handleResetLeaderboard = async () => {
    await postJson("/api/leaderboard/reset");
    setFeedback("Leaderboard da sessão zerado.");
  };

  return (
    <div className="min-h-screen bg-slate-950 p-6 text-slate-100">
      <div className="mx-auto max-w-5xl space-y-6">
        <header className="flex flex-wrap items-center justify-between gap-4 rounded-2xl border border-slate-800 bg-slate-900/90 p-5">
          <div>
            <h1 className="text-2xl font-black text-white">
              🎮 Brainrot Auto-Live — Painel de Controle
            </h1>
            <p className="text-sm text-slate-400">
              OBS Browser Source:{" "}
              <code className="rounded bg-slate-800 px-2 py-0.5 text-amber-300">
                http://localhost:5173/
              </code>{" "}
              • Preview 9:16:{" "}
              <a
                href="/?preview=1"
                target="_blank"
                rel="noreferrer"
                className="text-sky-400 underline"
              >
                Abrir Preview
              </a>
            </p>
          </div>
          <div className="flex flex-wrap gap-2 text-xs font-bold">
            <span
              className={`rounded-full px-3 py-1 ${
                wsConnected
                  ? "bg-emerald-500/20 text-emerald-300"
                  : "bg-rose-500/20 text-rose-300"
              }`}
            >
              WS Middleware: {wsConnected ? "ONLINE" : "OFFLINE"}
            </span>
            <span
              className={`rounded-full px-3 py-1 ${
                tiktokStatus.connected
                  ? "bg-emerald-500/20 text-emerald-300"
                  : "bg-slate-800 text-slate-300"
              }`}
            >
              TikTok: {tiktokStatus.connected ? `@${tiktokStatus.username}` : "Simulador"}
            </span>
          </div>
        </header>

        {feedback && (
          <div className="rounded-xl border border-sky-500/40 bg-sky-950/50 px-4 py-2.5 text-sm font-semibold text-sky-200">
            {feedback}
          </div>
        )}

        <div className="grid gap-6 md:grid-cols-2">
          <section className="rounded-2xl border border-slate-800 bg-slate-900/80 p-5 space-y-4">
            <h2 className="text-lg font-extrabold">📡 Conexão TikTok Live</h2>
            <form onSubmit={handleConnect} className="flex gap-2">
              <input
                type="text"
                value={tiktokUser}
                onChange={(e) => setTiktokUser(e.target.value)}
                placeholder="@seu_arroba_da_live"
                className="flex-1 rounded-xl border border-slate-700 bg-slate-950 px-3 py-2 text-sm text-white outline-none focus:border-sky-500"
              />
              <button
                type="submit"
                className="rounded-xl bg-sky-600 px-4 py-2 text-sm font-bold text-white hover:bg-sky-500"
              >
                Conectar
              </button>
              <button
                type="button"
                onClick={handleDisconnect}
                className="rounded-xl bg-slate-800 px-3 py-2 text-sm font-bold text-slate-300 hover:bg-slate-700"
              >
                Desconectar
              </button>
            </form>
            {tiktokStatus.lastError && (
              <p className="text-xs text-rose-400">Último erro: {tiktokStatus.lastError}</p>
            )}

            <div className="border-t border-slate-800 pt-4">
              <h3 className="text-sm font-bold text-slate-300 mb-2">
                🌍 Controle de Ciclos (Roblox)
              </h3>
              <div className="flex flex-wrap gap-2">
                {[1, 2, 3, 4, 5].map((stage) => (
                  <button
                    key={stage}
                    onClick={() => handleForceCycle(1, stage)}
                    className="rounded-lg bg-indigo-600/80 px-3 py-1.5 text-xs font-bold hover:bg-indigo-500"
                  >
                    Ciclo 1 • Fase {stage}
                  </button>
                ))}
                <button
                  onClick={() => handleForceCycle(2, 1)}
                  className="rounded-lg bg-rose-600 px-3 py-1.5 text-xs font-bold hover:bg-rose-500"
                >
                  Ciclo 2 • Boss Rush
                </button>
              </div>
              <div className="mt-3 rounded-xl bg-slate-950 p-3 text-xs text-slate-300">
                Estado atual: <strong>Ciclo {gameState.cycle}</strong> • Fase{" "}
                <strong>{gameState.stage}</strong> ({gameState.skyName}) •{" "}
                {gameState.cycle === 1
                  ? `${gameState.currentBlock}/${gameState.totalBlocks} blocos`
                  : `HP ${gameState.hp}/${gameState.maxHp}`}
              </div>
            </div>
          </section>

          <section className="rounded-2xl border border-slate-800 bg-slate-900/80 p-5 space-y-4">
            <div className="flex items-center justify-between">
              <h2 className="text-lg font-extrabold">🎁 Simulador de Presentes</h2>
              <button
                onClick={handleResetLeaderboard}
                className="rounded-lg bg-slate-800 px-2.5 py-1 text-xs font-bold text-slate-300 hover:bg-slate-700"
              >
                Zerar Placar
              </button>
            </div>

            <div className="flex gap-2">
              <input
                type="text"
                value={simUser}
                onChange={(e) => setSimUser(e.target.value)}
                placeholder="Nome do espectador"
                className="flex-1 rounded-xl border border-slate-700 bg-slate-950 px-3 py-2 text-sm text-white"
              />
              <input
                type="number"
                min={1}
                max={99}
                value={simCount}
                onChange={(e) => setSimCount(Math.max(1, Number(e.target.value) || 1))}
                className="w-20 rounded-xl border border-slate-700 bg-slate-950 px-3 py-2 text-sm text-white"
              />
            </div>

            <div className="grid grid-cols-2 gap-2">
              {gifts.map((g) => (
                <button
                  key={g.id}
                  onClick={() => handleSimulateGift(g.id)}
                  className={`flex items-center justify-between rounded-xl border px-3 py-2.5 text-left text-xs font-bold transition hover:scale-[1.01] ${
                    g.tier === "expensive"
                      ? "border-amber-400/70 bg-amber-950/50 text-amber-100"
                      : g.alignment === "help"
                        ? "border-emerald-500/50 bg-emerald-950/40 text-emerald-100"
                        : "border-rose-500/50 bg-rose-950/40 text-rose-100"
                  }`}
                >
                  <span>
                    {g.emoji} {g.label}{" "}
                    <span className="opacity-70">({g.diamondCost}🪙)</span>
                  </span>
                  <span className="text-[10px] uppercase">
                    {g.tier === "expensive" ? "FREEZE 2s" : `${g.blocksDelta} blk`}
                  </span>
                </button>
              ))}
            </div>

            <div className="rounded-xl bg-slate-950 p-3 text-xs text-slate-300">
              Total da sessão: <strong>{leaderboard.totalGifts}</strong> presentes •{" "}
              <strong>{leaderboard.totalCoins.toLocaleString("pt-BR")}</strong> coins
            </div>
          </section>
        </div>
      </div>
    </div>
  );
}
