import { describe, expect, it } from "vitest";
import { GAME_CONFIG, LEVELS, PRODUCTS, unlockedProducts } from "./config";

describe("approved game configuration", () => {
  it("defines the 90-minute, 15-team competition", () => {
    expect(GAME_CONFIG.teamCount).toBe(15);
    expect(GAME_CONFIG.adminCount).toBe(1);
    expect(GAME_CONFIG.durationSeconds / GAME_CONFIG.tickSeconds).toBe(180);
    expect(GAME_CONFIG.durationSeconds / GAME_CONFIG.monthSeconds).toBe(18);
    expect(GAME_CONFIG.startingCashPaise / 100).toBe(1_000_000);
  });
  it("unlocks products at the required levels", () => {
    expect(unlockedProducts(1).map(p => p.id)).toEqual(["earbuds", "smartwatch", "smartphone"]);
    expect(unlockedProducts(2).map(p => p.id)).toContain("tablet");
    expect(unlockedProducts(3)).toHaveLength(5);
  });
  it("keeps monetary values integer paise and positive", () => {
    for (const p of PRODUCTS) {
      for (const value of [p.costPaise, p.pricePaise, p.marketingCostPaise, p.researchCostPaise]) {
        expect(Number.isSafeInteger(value) && value > 0).toBe(true);
      }
    }
  });
  it("keeps employees and scoring consistent", () => {
    expect(Object.values(GAME_CONFIG.startingEmployees).reduce((a,b) => a+b,0)).toBe(10);
    expect(LEVELS[1].employeeLimit).toBeGreaterThanOrEqual(10);
    expect(Object.values(GAME_CONFIG.scoringWeights).reduce((a,b) => a+b,0)).toBe(100);
  });
});
