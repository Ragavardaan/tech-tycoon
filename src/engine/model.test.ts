import { describe, expect, it } from "vitest";
import { remainingTime, simulatedMonth, lagTicks } from "./model";
describe("read-only simulation presentation",()=>{
  it("formats initial, active and final time",()=>{
    expect(remainingTime(0)).toBe("90:00");
    expect(remainingTime(61)).toBe("88:59");
    expect(remainingTime(5400)).toBe("00:00");
    expect(remainingTime(9999)).toBe("00:00");
  });
  it("maps processed ticks to bounded months",()=>{
    expect(simulatedMonth(0)).toBe(1);
    expect(simulatedMonth(9)).toBe(1);
    expect(simulatedMonth(10)).toBe(2);
    expect(simulatedMonth(180)).toBe(18);
  });
  it("flags server catch-up without changing time",()=>{
    expect(lagTicks(59,1)).toBe(0);
    expect(lagTicks(90,1)).toBe(2);
    expect(lagTicks(5400,180)).toBe(0);
  });
});
