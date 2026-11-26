import type { GiftAlignment, LeaderboardEntry, LeaderboardState } from "../types.js";

export class LeaderboardService {
  private saboteurs = new Map<string, LeaderboardEntry>();
  private helpers = new Map<string, LeaderboardEntry>();
  private totalCoins = 0;
  private totalGifts = 0;

  recordGift(
    username: string,
    alignment: GiftAlignment,
    coins: number,
    giftCount: number,
    avatarUrl?: string
  ): LeaderboardState {
    const key = username.toLowerCase();
    const targetMap = alignment === "sabotage" ? this.saboteurs : this.helpers;
    const existing = targetMap.get(key);

    if (existing) {
      existing.coins += coins;
      existing.giftsCount += giftCount;
      if (avatarUrl) {
        existing.avatarUrl = avatarUrl;
      }
    } else {
      targetMap.set(key, {
        username,
        avatarUrl,
        coins,
        giftsCount: giftCount,
      });
    }

    this.totalCoins += coins;
    this.totalGifts += giftCount;
    return this.getLeaderboard();
  }

  getLeaderboard(): LeaderboardState {
    const sortDesc = (map: Map<string, LeaderboardEntry>): LeaderboardEntry[] =>
      Array.from(map.values())
        .sort((a, b) => b.coins - a.coins || b.giftsCount - a.giftsCount)
        .slice(0, 5);

    return {
      topSaboteurs: sortDesc(this.saboteurs),
      topHelpers: sortDesc(this.helpers),
      totalCoins: this.totalCoins,
      totalGifts: this.totalGifts,
    };
  }

  resetSession(): LeaderboardState {
    this.saboteurs.clear();
    this.helpers.clear();
    this.totalCoins = 0;
    this.totalGifts = 0;
    return this.getLeaderboard();
  }
}
