import type { GiftAlignment, GiftDefinition } from "../types.js";

export const GIFT_CATALOG: GiftDefinition[] = [
  {
    id: "rose",
    label: "Rosa",
    aliases: ["rose", "rosa"],
    diamondCost: 1,
    tier: "cheap",
    alignment: "sabotage",
    action: "push_back",
    blocksDelta: -3,
    hpDelta: -5,
    timeFreezeMs: 0,
    soundKey: "pop",
    emoji: "🌹",
    ttsTemplate: "{user} mandou uma Rosa!",
  },
  {
    id: "gg",
    label: "GG",
    aliases: ["gg", "good game"],
    diamondCost: 1,
    tier: "cheap",
    alignment: "sabotage",
    action: "mini_slap",
    blocksDelta: -2,
    hpDelta: -4,
    timeFreezeMs: 0,
    soundKey: "pop",
    emoji: "💥",
    ttsTemplate: "{user} deu um tapa com GG!",
  },
  {
    id: "ice_cream",
    label: "Sorvete",
    aliases: ["ice cream", "ice cream cone", "sorvete"],
    diamondCost: 1,
    tier: "cheap",
    alignment: "help",
    action: "push_forward",
    blocksDelta: 2,
    hpDelta: 5,
    timeFreezeMs: 0,
    soundKey: "pop",
    emoji: "🍦",
    ttsTemplate: "{user} deu um sorvetinho de impulso!",
  },
  {
    id: "heart_me",
    label: "Coração",
    aliases: ["heart me", "finger heart", "coracao", "coração", "heart"],
    diamondCost: 5,
    tier: "cheap",
    alignment: "help",
    action: "mini_heal",
    blocksDelta: 4,
    hpDelta: 10,
    timeFreezeMs: 0,
    soundKey: "pop",
    emoji: "💖",
    ttsTemplate: "{user} curou o boneco!",
  },
  {
    id: "doughnut",
    label: "Donut",
    aliases: ["doughnut", "donut", "rosquinha"],
    diamondCost: 30,
    tier: "cheap",
    alignment: "sabotage",
    action: "spawn_minibot",
    blocksDelta: -8,
    hpDelta: -14,
    timeFreezeMs: 0,
    soundKey: "minibot",
    emoji: "🍩",
    ttsTemplate: "{user} invocou um mini Brainrot!",
  },
  {
    id: "galaxy",
    label: "Galáxia",
    aliases: ["galaxy", "galaxia", "galáxia"],
    diamondCost: 1000,
    tier: "expensive",
    alignment: "sabotage",
    action: "spawn_boss_tuntun",
    blocksDelta: -50,
    hpDelta: -40,
    timeFreezeMs: 2000,
    soundKey: "tuntun",
    memeKey: "tuntun",
    emoji: "🌌",
    epic: false,
    ttsTemplate: "ATENÇÃO! {user} lançou uma GALÁXIA e invocou o Tuntun Sahur!",
  },
  {
    id: "lion",
    label: "Leão",
    aliases: ["lion", "leao", "leão"],
    diamondCost: 29999,
    tier: "expensive",
    alignment: "sabotage",
    action: "spawn_boss_tuntun",
    blocksDelta: -80,
    hpDelta: -65,
    timeFreezeMs: 2000,
    soundKey: "lion",
    memeKey: "lion",
    emoji: "🦁",
    epic: true,
    ttsTemplate: "ALERTA MÁXIMO! {user} mandou um LEÃO DEVASTADOR!",
  },
  {
    id: "universe",
    label: "Universo / Anjo",
    aliases: ["tiktok universe", "universe", "universo", "castle", "castelo", "angel"],
    diamondCost: 500,
    tier: "expensive",
    alignment: "help",
    action: "angel_boost",
    blocksDelta: 50,
    hpDelta: 100,
    timeFreezeMs: 2000,
    soundKey: "angel",
    memeKey: "angel",
    emoji: "👼",
    epic: true,
    ttsTemplate: "MILAGRE! {user} salvou a live com um IMPULSO ANGELICAL!",
  },
];

function normalizeGiftKey(value: string): string {
  return value
    .trim()
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "");
}

/**
 * Resolves any TikTok gift name/id and diamond cost into a deterministic game definition.
 */
export function resolveGift(
  giftNameOrId: string,
  diamondCost = 1,
  alignmentOverride?: GiftAlignment
): GiftDefinition {
  const normalized = normalizeGiftKey(giftNameOrId);
  const found = GIFT_CATALOG.find(
    (item) =>
      normalizeGiftKey(item.id) === normalized ||
      normalizeGiftKey(item.label) === normalized ||
      item.aliases.some((alias) => normalizeGiftKey(alias) === normalized)
  );

  if (found) {
    if (!alignmentOverride || alignmentOverride === found.alignment) {
      return found;
    }
    return {
      ...found,
      alignment: alignmentOverride,
      action:
        alignmentOverride === "help"
          ? found.tier === "expensive"
            ? "angel_boost"
            : "push_forward"
          : found.tier === "expensive"
            ? "spawn_boss_tuntun"
            : "push_back",
      blocksDelta: Math.abs(found.blocksDelta) * (alignmentOverride === "help" ? 1 : -1),
      hpDelta: Math.abs(found.hpDelta) * (alignmentOverride === "help" ? 1 : -1),
    };
  }

  const safeCost = Math.max(1, Number.isFinite(diamondCost) ? diamondCost : 1);
  const isExpensive = safeCost >= 100;
  const alignment: GiftAlignment = alignmentOverride ?? "sabotage";

  if (isExpensive) {
    return alignment === "help"
      ? {
          id: normalized || "custom_vip_help",
          label: giftNameOrId || "Presente VIP",
          aliases: [],
          diamondCost: safeCost,
          tier: "expensive",
          alignment: "help",
          action: "angel_boost",
          blocksDelta: 50,
          hpDelta: 80,
          timeFreezeMs: 2000,
          soundKey: "angel",
          memeKey: "angel",
          emoji: "✨",
          epic: safeCost >= 1000,
          ttsTemplate: "MILAGRE! {user} enviou " + (giftNameOrId || "Presente VIP") + "!",
        }
      : {
          id: normalized || "custom_vip_sabotage",
          label: giftNameOrId || "Presente VIP",
          aliases: [],
          diamondCost: safeCost,
          tier: "expensive",
          alignment: "sabotage",
          action: "spawn_boss_tuntun",
          blocksDelta: -50,
          hpDelta: -40,
          timeFreezeMs: 2000,
          soundKey: "tuntun",
          memeKey: "tuntun",
          emoji: "☄️",
          epic: safeCost >= 1000,
          ttsTemplate: "BOMBA! {user} enviou " + (giftNameOrId || "Presente VIP") + "!",
        };
  }

  return alignment === "help"
    ? {
        id: normalized || "custom_help",
        label: giftNameOrId || "Ajuda",
        aliases: [],
        diamondCost: safeCost,
        tier: "cheap",
        alignment: "help",
        action: "push_forward",
        blocksDelta: Math.min(15, Math.max(2, Math.round(safeCost / 2))),
        hpDelta: Math.min(20, Math.max(5, safeCost)),
        timeFreezeMs: 0,
        soundKey: "pop",
        emoji: "💚",
        ttsTemplate: "{user} ajudou o boneco!",
      }
    : {
        id: normalized || "custom_sabotage",
        label: giftNameOrId || "Sabotagem",
        aliases: [],
        diamondCost: safeCost,
        tier: "cheap",
        alignment: "sabotage",
        action: "mini_bomb",
        blocksDelta: -Math.min(15, Math.max(2, Math.round(safeCost / 2))),
        hpDelta: -Math.min(20, Math.max(5, safeCost)),
        timeFreezeMs: 0,
        soundKey: "pop",
        emoji: "💣",
        ttsTemplate: "{user} sabotou o boneco!",
      };
}
