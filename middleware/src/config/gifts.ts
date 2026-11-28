import type { GiftAlignment, GiftDefinition } from "../types.js";

/**
 * Official 5x5 Brainrot Gift Catalog calibrated for the 7,500-block journey
 * (5 paths x 1,500 blocks each).
 */
export const GIFT_CATALOG: GiftDefinition[] = [
  // ================= BEM (HELP) =================
  {
    id: "heart_me",
    label: "Patapim (Heart Me)",
    aliases: ["heart me", "heart_me", "coracao", "coração", "patapim", "chill guy", "heart"],
    diamondCost: 1,
    tier: "cheap",
    alignment: "help",
    action: "mini_heal",
    blocksDelta: 120,
    hpDelta: 15,
    timeFreezeMs: 0,
    soundKey: "pop",
    emoji: "🌿",
    ttsTemplate: "{user} mandou Patapim! Mais 120 passos!",
  },
  {
    id: "finger_heart",
    label: "Trippi Troppi (Finger Heart)",
    aliases: ["finger heart", "finger_heart", "trippi troppi", "trippi_troppi", "chimpanzini", "bananini"],
    diamondCost: 5,
    tier: "cheap",
    alignment: "help",
    action: "push_forward",
    blocksDelta: 150,
    hpDelta: 10,
    timeFreezeMs: 0,
    soundKey: "pop",
    emoji: "🐱",
    ttsTemplate: "{user} invocou Trippi Troppi! Mais 150 passos!",
  },
  {
    id: "ice_cream",
    label: "Tralalero (Sorvete)",
    aliases: ["ice cream", "ice cream cone", "ice_cream", "sorvete", "tralalero", "tralalero tralala"],
    diamondCost: 10,
    tier: "cheap",
    alignment: "help",
    action: "push_forward",
    blocksDelta: 250,
    hpDelta: 15,
    timeFreezeMs: 0,
    soundKey: "pop",
    emoji: "🦈",
    ttsTemplate: "{user} chamou Tralalero! Mais 250 passos!",
  },
  {
    id: "doughnut",
    label: "Chimpanzini (Rosquinha)",
    aliases: ["doughnut", "donut", "rosquinha", "chimpanzini", "chimpanzini bananini", "bailarina", "cappucina"],
    diamondCost: 30,
    tier: "cheap",
    alignment: "help",
    action: "mini_heal",
    blocksDelta: 750,
    hpDelta: 30,
    timeFreezeMs: 0,
    soundKey: "angel",
    emoji: "🐒",
    ttsTemplate: "{user} lançou Chimpanzini! Mais 750 passos!",
  },
  {
    id: "universe",
    label: "Bombardino (VIP Bem)",
    aliases: [
      "tiktok universe",
      "universe",
      "universo",
      "lion",
      "leao",
      "leão",
      "bombardino",
      "gigachad",
      "castle",
      "castelo",
    ],
    diamondCost: 500,
    tier: "expensive",
    alignment: "help",
    action: "angel_boost",
    blocksDelta: 3000,
    hpDelta: 100,
    timeFreezeMs: 2000,
    soundKey: "angel",
    memeKey: "angel",
    emoji: "🐊",
    epic: true,
    ttsTemplate: "MILAGRE SUPREMO! {user} invocou BOMBARDINO! Mais 3000 passos!",
  },

  // ================= MAL (SABOTAGE) =================
  {
    id: "rose",
    label: "Ramar (Rosa)",
    aliases: ["rose", "rosa", "ramar", "skibidi", "skibidi toilet"],
    diamondCost: 1,
    tier: "cheap",
    alignment: "sabotage",
    action: "push_back",
    blocksDelta: -75,
    hpDelta: -6,
    timeFreezeMs: 0,
    soundKey: "pop",
    emoji: "🐪",
    ttsTemplate: "{user} mandou Ramar! Menos 75 passos!",
  },
  {
    id: "gg",
    label: "Boneca (GG)",
    aliases: ["gg", "good game", "boneca", "67", "meme 67"],
    diamondCost: 1,
    tier: "cheap",
    alignment: "sabotage",
    action: "mini_slap",
    blocksDelta: -100,
    hpDelta: -8,
    timeFreezeMs: 0,
    soundKey: "pop",
    emoji: "🪆",
    ttsTemplate: "{user} mandou Boneca! Menos 100 passos!",
  },
  {
    id: "corgi",
    label: "Lirili (Corgi)",
    aliases: ["corgi", "lirili", "larila", "lirili larila"],
    diamondCost: 299,
    tier: "cheap",
    alignment: "sabotage",
    action: "spawn_minibot",
    blocksDelta: -750,
    hpDelta: -22,
    timeFreezeMs: 0,
    soundKey: "minibot",
    emoji: "🐘",
    ttsTemplate: "{user} soltou Lirili! Menos 750 passos!",
  },
  {
    id: "money_gun",
    label: "Bombombini (Money Gun)",
    aliases: ["money gun", "money_gun", "arma de dinheiro", "bombombini", "bombardiro", "crocodilo"],
    diamondCost: 500,
    tier: "cheap",
    alignment: "sabotage",
    action: "mini_bomb",
    blocksDelta: -1250,
    hpDelta: -32,
    timeFreezeMs: 0,
    soundKey: "minibot",
    emoji: "💣",
    ttsTemplate: "PERIGO! {user} chamou Bombombini! Menos 1250 passos!",
  },
  {
    id: "galaxy",
    label: "Sahur (VIP Mal)",
    aliases: ["galaxy", "galaxia", "galáxia", "tuntun", "tung tung", "sahur"],
    diamondCost: 1000,
    tier: "expensive",
    alignment: "sabotage",
    action: "spawn_boss_tuntun",
    blocksDelta: -2250,
    hpDelta: -50,
    timeFreezeMs: 2000,
    soundKey: "tuntun",
    memeKey: "tuntun",
    emoji: "🪵",
    epic: true,
    ttsTemplate: "ALERTA MÁXIMO! {user} invocou SAHUR! Menos 2250 passos!",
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
 * Resolves any TikTok gift name/id and diamond cost into a calibrated 7,500-block game definition.
 * Includes a coin-tier fallback for unlisted seasonal gifts.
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
  const alignment: GiftAlignment = alignmentOverride ?? "sabotage";
  const label = giftNameOrId?.trim() || "Presente Sazonal";

  // VIP fallback (>= 1000 coins)
  if (safeCost >= 1000) {
    return alignment === "help"
      ? {
          id: normalized || "seasonal_vip_help",
          label,
          aliases: [],
          diamondCost: safeCost,
          tier: "expensive",
          alignment: "help",
          action: "angel_boost",
          blocksDelta: 3000,
          hpDelta: 100,
          timeFreezeMs: 2000,
          soundKey: "angel",
          memeKey: "angel",
          emoji: "🗿",
          epic: true,
          ttsTemplate: `MILAGRE! {user} enviou ${label}!`,
        }
      : {
          id: normalized || "seasonal_vip_sabotage",
          label,
          aliases: [],
          diamondCost: safeCost,
          tier: "expensive",
          alignment: "sabotage",
          action: "spawn_boss_tuntun",
          blocksDelta: -2250,
          hpDelta: -50,
          timeFreezeMs: 2000,
          soundKey: "tuntun",
          memeKey: "tuntun",
          emoji: "🪵",
          epic: true,
          ttsTemplate: `BOMBA VIP! {user} enviou ${label}!`,
        };
  }

  // Heavy non-VIP fallback (200..999 coins)
  if (safeCost >= 200) {
    return alignment === "help"
      ? {
          id: normalized || "seasonal_heavy_help",
          label,
          aliases: [],
          diamondCost: safeCost,
          tier: "cheap",
          alignment: "help",
          action: "mini_heal",
          blocksDelta: 750,
          hpDelta: 30,
          timeFreezeMs: 0,
          soundKey: "angel",
          emoji: "🩰",
          ttsTemplate: `{user} enviou ${label}! Mais 750 passos!`,
        }
      : {
          id: normalized || "seasonal_heavy_sabotage",
          label,
          aliases: [],
          diamondCost: safeCost,
          tier: "cheap",
          alignment: "sabotage",
          action: "spawn_minibot",
          blocksDelta: -750,
          hpDelta: -22,
          timeFreezeMs: 0,
          soundKey: "minibot",
          emoji: "🐘",
          ttsTemplate: `{user} enviou ${label}! Menos 750 passos!`,
        };
  }

  // Medium fallback (10..199 coins)
  if (safeCost >= 10) {
    return alignment === "help"
      ? {
          id: normalized || "seasonal_med_help",
          label,
          aliases: [],
          diamondCost: safeCost,
          tier: "cheap",
          alignment: "help",
          action: "push_forward",
          blocksDelta: 250,
          hpDelta: 15,
          timeFreezeMs: 0,
          soundKey: "pop",
          emoji: "🦈",
          ttsTemplate: `{user} enviou ${label}! Mais 250 passos!`,
        }
      : {
          id: normalized || "seasonal_med_sabotage",
          label,
          aliases: [],
          diamondCost: safeCost,
          tier: "cheap",
          alignment: "sabotage",
          action: "mini_bomb",
          blocksDelta: -250,
          hpDelta: -12,
          timeFreezeMs: 0,
          soundKey: "minibot",
          emoji: "💥",
          ttsTemplate: `{user} enviou ${label}! Menos 250 passos!`,
        };
  }

  // Light fallback (< 10 coins)
  return alignment === "help"
    ? {
        id: normalized || "seasonal_light_help",
        label,
        aliases: [],
        diamondCost: safeCost,
        tier: "cheap",
        alignment: "help",
        action: "push_forward",
        blocksDelta: 120,
        hpDelta: 15,
        timeFreezeMs: 0,
        soundKey: "pop",
        emoji: "😎",
        ttsTemplate: `{user} ajudou com ${label}!`,
      }
    : {
        id: normalized || "seasonal_light_sabotage",
        label,
        aliases: [],
        diamondCost: safeCost,
        tier: "cheap",
        alignment: "sabotage",
        action: "push_back",
        blocksDelta: -75,
        hpDelta: -6,
        timeFreezeMs: 0,
        soundKey: "pop",
        emoji: "🚽",
        ttsTemplate: `{user} sabotou com ${label}!`,
      };
}
