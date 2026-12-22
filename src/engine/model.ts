import type { CompetitionState } from "../game/types";
export type EngineCompany = {
  id: string; slot: number; name: string | null; cash: number; profit: number;
  revenue: number; expenses: number; arrears: number; satisfaction: number; efficiency: number; level: number;
};
export type Department = "production" | "sales" | "operations";
export type Line = {line:number;product:string|null;enabled:boolean;target:number;machineLevel:number;batchProduct:string|null;quantity:number|null;due:number|null};
export type PendingUpgrade = {kind:"company"|"machine"|"workstation";line:number|null;department:Department|null;toLevel:number;due:number};
export type Product = {id:string;name:string;unlockLevel:number;cost:number;price:number;batch:number;duration:number};
export type Level = {level:number;name:string;cost:number;duration:number;employeeLimit:number;lines:number;warehouse:number};
export type BusinessRules = {hireCost:number;salary:number;machineCosts:number[];workstationCosts:number[];equipmentSeconds:number[];loanAmount:number;loanRepayment:number;loanThreshold:number;loanCutoff:number};
export type ResearchType="manufacturing_optimization"|"product_innovation"|"production_automation";
export type AdvisorOffer={id:string;product:string;kind:"marketing"|"research";researchType:ResearchType|null;cost:number;offered:number;expires:number};
export type MarketOption={choice:number;label:string;description:string};
export type MarketTemplate={id:string;title:string;description:string;used:boolean;options:MarketOption[]};
export type MarketEvent={id:string;title:string;description:string;start:number;deadline:number;options:MarketOption[];submittedChoice:number|null};
export type MarketResult={id:string;title:string;choice:number;timedOut:boolean;label:string;resolved:number;outcome:{appliedChoice:number;fallback:boolean;cashDelta:number;profitDelta:number;satisfactionDelta:number}};
export type EngineSnapshot = {
  /** Monotonic browser receipt anchor; never sent to the database. */
  receivedAt?:number;
  /** Configured active game seconds, supplied by schema 10. */
  durationSeconds?:number;
  marketEvent?:MarketEvent|null;
  marketResult?:MarketResult|null;
  marketTemplates?:MarketTemplate[];
  marketSubmitted?:number;
  advisorOffer?:AdvisorOffer|null;
  advisorMarketing?:{product:string;start:number;end:number}[];
  advisorResearch?:{product:string;type:ResearchType}[];
  status: CompetitionState;
  elapsed: number;
  processedTick: number;
  rehearsal?:boolean; schedulerActive?:boolean;
  companies: EngineCompany[];
  inventory?: {product:string;quantity:number;sold:number;pricing:string}[];
  lines?: Line[];
  workforce?: {department:Department;count:number}[];
  workstations?: {department:Department;level:number}[];
  upgrades?: PendingUpgrade[];
  loan?: {principal:number;outstanding:number}|null;
  products?: Product[];
  levels?: Level[];
  rules?:BusinessRules;
};
export function remainingTime(elapsed:number,duration=5400):string {
  const seconds=duration-Math.min(duration,Math.max(0,Math.floor(elapsed)));
  return [Math.floor(seconds/60),seconds%60].map(n=>String(n).padStart(2,"0")).join(":");
}
export function simulatedMonth(processedTick:number,duration=5400):number {
  return Math.min(duration/300, Math.max(1,Math.floor(processedTick/10)+1));
}
export function lagTicks(elapsed:number,processedTick:number,duration=5400):number {
  return Math.max(0,Math.floor(Math.min(duration,Math.max(0,elapsed))/30)-processedTick);
}

export function gameDuration(snapshot:Pick<EngineSnapshot,"durationSeconds">){return snapshot.durationSeconds??5400;}
