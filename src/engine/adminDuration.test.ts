import {describe,expect,it} from "vitest";
import {remainingTime,simulatedMonth,lagTicks} from "./model";
import {mergeSync,displayElapsed} from "./sync";
import type {EngineSnapshot} from "./model";
describe("administrator duration",()=>{
  it("keeps 30-second ticks and 5-minute months for every allowed game length",()=>{
    expect(remainingTime(0,900)).toBe("15:00");
    expect(remainingTime(0,7200)).toBe("120:00");
    expect(simulatedMonth(30,900)).toBe(3);
    expect(simulatedMonth(240,7200)).toBe(24);
    expect(lagTicks(7170,238,7200)).toBe(1);
  });
  it("accepts extended snapshot beyond former 90-minute cap and clamps projected time",()=>{
    const s:EngineSnapshot={status:"running",elapsed:7199,processedTick:239,companies:[],durationSeconds:7200};
    const a=mergeSync({revision:"extended",elapsed:7199,status:"running",processedTick:239,snapshot:s},null,null,1000);
    expect(displayElapsed(a.snapshot,4000)).toBe(7200);
    const b=mergeSync({revision:"extended",elapsed:7200,status:"running",processedTick:239,snapshot:null},a.snapshot,a.revision,2000);
    expect(b.snapshot.durationSeconds).toBe(7200);
    expect(()=>mergeSync({revision:"extended",elapsed:7201,status:"running",processedTick:239,snapshot:null},a.snapshot,a.revision,2000)).toThrow();
  });
  it("requires new full snapshot when duration changes",()=>{
    const s:EngineSnapshot={status:"waiting",elapsed:0,processedTick:0,companies:[],durationSeconds:5400};
    const a=mergeSync({revision:"old",elapsed:0,status:"waiting",processedTick:0,snapshot:s},null,null,0);
    expect(()=>mergeSync({revision:"new",elapsed:0,status:"waiting",processedTick:0,snapshot:null},a.snapshot,a.revision,0)).toThrow();
    const b=mergeSync({revision:"new",elapsed:0,status:"waiting",processedTick:0,snapshot:{...s,durationSeconds:3600}},a.snapshot,a.revision,0);
    expect(remainingTime(b.snapshot.elapsed,b.snapshot.durationSeconds)).toBe("60:00");
  });
});
