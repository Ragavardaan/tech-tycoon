import type { AccountRole, CompetitionState } from "../game/types";

export type Membership = {
  session_id: string;
  user_id: string;
  role: AccountRole;
  company_id: string | null;
};
export type GameSession = {
  id: string;
  name: string;
  status: CompetitionState;
  created_at: string;
};
export type Company = {
  id: string;
  slot: number;
  name: string | null;
  level: number;
  cash_paise: number;
  satisfaction: number;
};
export type Workforce = { department: string; employee_count: number };
export type Profile = {
  userId: string;
  membership: Membership;
  competition: GameSession;
  companies: Company[];
  workforce: Workforce[];
};
export type Route = "login" | "team" | "admin" | "unknown";

export function parseRoute(hash: string): Route {
  if (hash === "" || hash === "#/" || hash === "#/login") return "login";
  if (hash === "#/team") return "team";
  if (hash === "#/admin") return "admin";
  return "unknown";
}
export function routeFor(role: AccountRole): "#/team" | "#/admin" {
  return role === "admin" ? "#/admin" : "#/team";
}
export function canOpen(route: Route, role: AccountRole): boolean {
  return route === role;
}
export function chooseSession(sessions: GameSession[]): GameSession | undefined {
  const sorted = [...sessions].sort((a, b) => b.created_at.localeCompare(a.created_at) || a.id.localeCompare(b.id));
  return sorted.find(s => ["waiting", "running", "paused", "market_event"].includes(s.status)) ?? sorted[0];
}
export function formatMoney(paise: number): string {
  return (paise / 100).toLocaleString("en-IN", { style: "currency", currency: "INR", maximumFractionDigits: 2 });
}

// The Auth email is an internal identifier, never a player-facing form field.
export const AUTH_DOMAIN = "techtycoon.example";
export function usernameToEmail(input: string): string | null {
  const username = input.trim().toLowerCase();
  return /^(admin|team(?:0[1-9]|1[0-5]))$/.test(username) ? username + "@" + AUTH_DOMAIN : null;
}
