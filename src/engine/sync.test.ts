import { describe,expect,it } from "vitest";
import type { EngineSnapshot } from "./model";
import { displayElapsed,mergeSync,pollDelay } from "./sync";
const base:EngineSnapshot={status:"running",elapsed:90,processedTick:3,companies:[]};
describe("conditional synchronization",()=>{
  it("accepts full and merges lightweight while preserving data references",()=>{
    const a=mergeSync({revision:"a",elapsed:90,status:"running",processedTick:3,snapshot:base},null,null,1000);
    const b=mergeSync({revision:"a",elapsed:94,status:"running",processedTick:3,snapshot:null},a.snapshot,a.revision,5000);
    expect(a.full).toBe(true);expect(b.full).toBe(false);expect(b.snapshot.elapsed).toBe(94);
    expect(b.snapshot.companies).toBe(base.companies);
  });
  it("rejects delta without matching full state",()=>{
    const r={revision:"a",elapsed:90,status:"running",processedTick:3,snapshot:null};
    expect(()=>mergeSync(r,null,null,0)).toThrow();
    expect(()=>mergeSync(r,base,"b",0)).toThrow();
    expect(()=>mergeSync({...r,status:"paused"},base,"a",0)).toThrow();
  });
  it("uses monotonic display time, freezes when paused or stale and caps prediction",()=>{
    const s={...base,receivedAt:1000};
    expect(displayElapsed(s,4500)).toBe(93);
    expect(displayElapsed(s,4500,true)).toBe(90);
    expect(displayElapsed({...s,status:"paused"},4500)).toBe(90);
    expect(displayElapsed(s,50000)).toBe(98);
    expect(displayElapsed({...s,elapsed:5399},4500)).toBe(5400);
  });
  it("bounds polling and reconnect backoff",()=>{
    expect(pollDelay("running",false,0,400)).toBe(4400);
    expect(pollDelay("market_event",false,0)).toBe(4000);
    expect(pollDelay("waiting",false,0)).toBe(8000);
    expect(pollDelay("running",true,0)).toBe(12000);
    expect(pollDelay("running",false,20)).toBe(20000);
  });
});
