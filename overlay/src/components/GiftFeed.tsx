import type { OverlayGiftPayload } from "../types";

interface Props {
  gifts: OverlayGiftPayload[];
}

export function GiftFeed({ gifts }: Props) {
  if (gifts.length === 0) return null;

  return (
    <div className="pointer-events-none flex flex-col items-end gap-1.5 px-3">
      {gifts.map((gift) => {
        const isHelp = gift.alignment === "help";
        const deltaLabel =
          gift.blocksDelta > 0
            ? `+${gift.blocksDelta} BLOCOS`
            : `${gift.blocksDelta} BLOCOS`;

        return (
          <div
            key={gift.id}
            className={`animate-toast flex items-center gap-2 rounded-xl border px-3 py-1.5 text-white shadow-lg backdrop-blur-md ${
              isHelp
                ? "border-emerald-400/70 bg-emerald-950/85"
                : "border-rose-400/70 bg-rose-950/85"
            }`}
          >
            <span className="text-xl leading-none">{gift.emoji}</span>
            <div className="text-xs leading-tight">
              <div className="font-black">
                {gift.user}{" "}
                <span className="font-semibold text-white/80">
                  x{gift.count} {gift.giftLabel}
                </span>
              </div>
              <div
                className={`text-[10px] font-extrabold uppercase ${
                  isHelp ? "text-emerald-300" : "text-rose-300"
                }`}
              >
                {deltaLabel}
              </div>
            </div>
          </div>
        );
      })}
    </div>
  );
}
