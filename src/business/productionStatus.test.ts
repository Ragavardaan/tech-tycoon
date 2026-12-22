import { describe,expect,it } from "vitest";
import { productionCapacity,staffForLines } from "./productionStatus";
describe("production workforce rule",()=>{
  it("matches integer SQL capacity including the minimum of one",()=>{
    expect([0,1,4,5,7,8,10,12].map(n=>productionCapacity(n,4))).toEqual([0,1,1,2,2,3,4,4]);
    expect(productionCapacity(12,2)).toBe(2);
    expect([1,2,3,4].map(staffForLines)).toEqual([1,5,8,10]);
  });
});
