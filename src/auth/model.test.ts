import { describe, it, expect } from "vitest";
import { canOpen, chooseSession, parseRoute, routeFor, usernameToEmail } from "./model";
import type { GameSession } from "./model";
describe("account routing", () => {
  it("only accepts the exact recognized routes", () => {
    expect(parseRoute("#/admin")).toBe("admin");
    expect(parseRoute("#/team")).toBe("team");
    expect(parseRoute("")).toBe("login");
    expect(parseRoute("#/administrator")).toBe("unknown");
  });
  it("keeps team and admin routes separate", () => {
    expect(routeFor("team")).toBe("#/team");
    expect(routeFor("admin")).toBe("#/admin");
    expect(canOpen("admin", "team")).toBe(false);
    expect(canOpen("team", "admin")).toBe(false);
    expect(canOpen("team", "team")).toBe(true);
    expect(canOpen("admin", "admin")).toBe(true);
  });
});
describe("session selection", () => {
  const a: GameSession = {id:"a",name:"Old",status:"results_published",created_at:"2026-12-01T00:00:00Z"};
  const b: GameSession = {id:"b",name:"Active",status:"waiting",created_at:"2026-12-02T00:00:00Z"};
  it("prioritizes the active authorized session", () => expect(chooseSession([a,b])).toEqual(b));
  it("retains access to latest completed session if no active session", () => expect(chooseSession([a])).toEqual(a));
  it("returns undefined for no memberships", () => expect(chooseSession([])).toBeUndefined());
});

describe("issued usernames", () => {
  it("maps all 17 fixed names and admin", () => {
    for (let i=1;i<=17;i++) {
      const user="team"+String(i).padStart(2,"0");
      expect(usernameToEmail(user)).toBe(user+"@techtycoon.example");
    }
    expect(usernameToEmail(" ADMIN ")).toBe("admin@techtycoon.example");
  });
  it("rejects email addresses, unauthorized slots and malformed names",()=>{
    for (const input of ["team00","team18","team1","team01@example.com","anyone","admin2",""]) expect(usernameToEmail(input)).toBeNull();
  });
});
