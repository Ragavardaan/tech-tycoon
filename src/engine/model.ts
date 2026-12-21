import type { CompetitionState } from "../game/types";
export type EngineCompany = {
  id: string; slot: number; name: string | null; cash: number; profit: number;
  revenue: number; expenses: number; arrears: number; satisfaction: number; efficiency: number; level: number;
};
export type EngineSnapshot = {
  status: CompetitionState;
  elapsed: number;
  processedTick: number;
  companies: EngineCompany[];
  inventory?: {product:string;quantity:number;sold:number;pricing:string}[];
  lines?: {line:number;product:string|null;enabled:boolean;quantity:number|null;due:number|null}[];
};
export function remainingTime(elapsed:number):string {
  const seconds=5400-Math.min(5400,Math.max(0,Math.floor(elapsed)));
  return [Math.floor(seconds/60),seconds%60].map(n=>String(n).padStart(2,"0")).join(":");
}
export function simulatedMonth(processedTick:number):number {
  return Math.min(18, Math.max(1,Math.floor(processedTick/10)+1));
}
export function lagTicks(elapsed:number,processedTick:number):number {
  return Math.max(0,Math.floor(Math.min(5400,Math.max(0,elapsed))/30)-processedTick);
}
