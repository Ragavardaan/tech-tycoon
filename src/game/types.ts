import type { ProductId } from "./config";

export type AccountRole = "team" | "admin";
export type CompetitionState = "waiting" | "running" | "paused" | "market_event" | "finished" | "results_published";
export type ResearchType = "manufacturing_optimization" | "product_innovation" | "production_automation";
export type OpportunityKind = "marketing" | "research";

// Domain contracts; database-specific row types will be generated after the schema.
export type Opportunity = {
  id: string;
  productId: ProductId;
  costPaise: number;
  offeredAtSimulationSecond: number;
  expiresAtSimulationSecond: number;
} & ({ kind: "marketing" } | { kind: "research"; researchType: ResearchType });
