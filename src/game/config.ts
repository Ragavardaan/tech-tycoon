// Approved Module 1 v4.1 baseline; provisional values until balancing.
// Frontend reference data only. The backend will own every authoritative calculation.
export const GAME_CONFIG = {
  title: "Tech Tycoon",
  event: "Gyan Mitra 2027",
  eventDate: "2027-02-19",
  teamCount: 15,
  adminCount: 1,
  durationSeconds: 5400,
  tickSeconds: 30,
  monthSeconds: 300,
  startingCashPaise: 100_000_000,
  startingSatisfaction: 70,
  marketDecisionSeconds: 60,
  npcOfferSeconds: 120,
  npcIntervalMinSeconds: 360,
  npcIntervalMaxSeconds: 480,
  startingEmployees: { production: 5, sales: 3, operations: 2 },
  pricing: {
    budget: { pricePercent: 90, demandPercent: 130 },
    standard: { pricePercent: 100, demandPercent: 100 },
    premium: { pricePercent: 115, demandPercent: 70 },
  },
  scoringWeights: { netWorth: 50, netProfit: 25, satisfaction: 15, efficiency: 10 },
} as const;

export const PRODUCTS = [
  { id: "earbuds", name: "Earbuds", unlockLevel: 1, costPaise: 60_000, pricePaise: 100_000, batch: 60, durationSeconds: 30, demandPerTick: 30, marketingCostPaise: 1_000_000, researchCostPaise: 3_500_000 },
  { id: "smartwatch", name: "Smartwatch", unlockLevel: 1, costPaise: 140_000, pricePaise: 220_000, batch: 30, durationSeconds: 60, demandPerTick: 15, marketingCostPaise: 1_500_000, researchCostPaise: 4_500_000 },
  { id: "smartphone", name: "Smartphone", unlockLevel: 1, costPaise: 600_000, pricePaise: 900_000, batch: 10, durationSeconds: 60, demandPerTick: 5, marketingCostPaise: 2_000_000, researchCostPaise: 6_000_000 },
  { id: "tablet", name: "Tablet", unlockLevel: 2, costPaise: 900_000, pricePaise: 1_350_000, batch: 6, durationSeconds: 90, demandPerTick: 3, marketingCostPaise: 2_500_000, researchCostPaise: 8_000_000 },
  { id: "laptop", name: "Laptop", unlockLevel: 3, costPaise: 1_800_000, pricePaise: 2_600_000, batch: 4, durationSeconds: 90, demandPerTick: 2, marketingCostPaise: 3_000_000, researchCostPaise: 10_000_000 },
] as const;
export type ProductId = (typeof PRODUCTS)[number]["id"];
export type CompanyLevel = 1 | 2 | 3;
export type PricingStrategy = keyof typeof GAME_CONFIG.pricing;
export type EmployeeRole = keyof typeof GAME_CONFIG.startingEmployees;

export const LEVELS = {
  1: { name: "Startup", upgradeCostPaise: 0, constructionSeconds: 0, employeeLimit: 14, productionLines: 2, warehouseCapacity: 300 },
  2: { name: "Enterprise", upgradeCostPaise: 25_000_000, constructionSeconds: 180, employeeLimit: 22, productionLines: 3, warehouseCapacity: 600 },
  3: { name: "Corporation", upgradeCostPaise: 50_000_000, constructionSeconds: 300, employeeLimit: 30, productionLines: 4, warehouseCapacity: 1000 },
} as const;

export function unlockedProducts(level: CompanyLevel) {
  return PRODUCTS.filter((product) => product.unlockLevel <= level);
}
