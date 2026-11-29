import { useMemo } from "react";
import { AdminPanel } from "./components/AdminPanel";
import { useAudioManager } from "./hooks/useAudioManager";
import { useMiddlewareSocket } from "./hooks/useMiddlewareSocket";

export function App() {
  const { handleGiftAudio, playMemeSfx, unlockAudio, audioUnlocked } =
    useAudioManager();

  const {
    wsConnected,
    gameState,
    leaderboard,
    tiktokStatus,
  } = useMiddlewareSocket({
    onCheapGift: handleGiftAudio,
    onExpensiveGift: handleGiftAudio,
    onCycleEvent: (evt) => playMemeSfx(evt.soundKey),
  });

  const route = useMemo(() => {
    const pathname = window.location.pathname;
    const hash = window.location.hash;
    const params = new URLSearchParams(window.location.search);
    return {
      isAdmin: pathname.startsWith("/admin") || hash.startsWith("#/admin"),
      isChroma: params.get("chroma") === "1",
      isPreview: params.get("preview") === "1",
    };
  }, []);

  if (route.isAdmin) {
    return (
      <AdminPanel
        wsConnected={wsConnected}
        gameState={gameState}
        leaderboard={leaderboard}
        tiktokStatus={tiktokStatus}
        onUnlockAudio={unlockAudio}
      />
    );
  }

  const hudImageUrl = (import.meta.env.VITE_HUD_IMAGE_URL ?? "").trim();

  const overlayContent = (
    <div
      className="relative h-full w-full overflow-hidden bg-transparent select-none"
      style={{
        backgroundColor: route.isChroma ? "#00FF00" : "transparent",
      }}
    >
      {hudImageUrl && (
        <img
          src={hudImageUrl}
          alt="HUD de Presentes"
          className="pointer-events-none absolute top-[12%] left-1/2 z-30 w-[92%] max-w-full -translate-x-1/2 object-contain select-none"
        />
      )}

      {route.isPreview && !audioUnlocked && (
        <button
          onClick={unlockAudio}
          className="absolute bottom-3 left-3 z-50 rounded-lg bg-amber-500 px-3 py-1.5 text-xs font-black text-black shadow-lg"
        >
          🔊 Ativar Áudio Preview
        </button>
      )}
    </div>
  );

  if (route.isPreview) {
    return (
      <div className="flex min-h-screen w-full items-center justify-center bg-slate-900 p-6">
        <div className="relative h-[720px] w-[405px] overflow-hidden rounded-[2.2rem] border-4 border-slate-700 bg-transparent shadow-2xl">
          {overlayContent}
        </div>
      </div>
    );
  }

  return (
    <div className="flex h-screen w-screen items-center justify-center overflow-hidden bg-transparent">
      <div className="w-full max-w-[56vh] aspect-[9/16] mx-auto relative overflow-hidden bg-transparent">
        {overlayContent}
      </div>
    </div>
  );
}

export default App;
