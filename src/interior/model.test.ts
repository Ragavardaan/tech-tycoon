import { describe,expect,it } from "vitest";
import { batchProgress,interiorData,ROOM_INFO,isoInterior,toScreen,floorAt,roomAt } from "./model";
import type { EngineCompany,EngineSnapshot,Line,Product } from "../engine/model";
const company:EngineCompany={id:"a",slot:1,name:"Test",level:2,cash:100,profit:0,revenue:0,expenses:0,arrears:0,satisfaction:70,efficiency:0};
const product:Product={id:"p",name:"Earbuds",unlockLevel:1,cost:60000,price:100000,batch:60,duration:60};
const line:Line={line:1,product:"p",enabled:true,target:100,machineLevel:2,batchProduct:"p",quantity:40,due:120};
const snapshot:EngineSnapshot={
  status:"running",elapsed:90,processedTick:3,companies:[company],products:[product],
  lines:[{...line,line:2,due:null,batchProduct:null,quantity:null},line],
  inventory:[{product:"p",quantity:25,sold:10,pricing:"standard"}],
  workforce:[{department:"production",count:6},{department:"sales",count:5},{department:"operations",count:3}],
  workstations:[{department:"production",level:3},{department:"operations",level:2}],
  upgrades:[{kind:"machine",line:1,department:null,toLevel:3,due:150},{kind:"company",line:null,department:null,toLevel:3,due:390}],
  levels:[{level:2,name:"Enterprise",cost:25000000,duration:180,employeeLimit:22,lines:3,warehouse:600}]
};
describe("interior snapshot presentation",()=>{
  it("derives batch progress from server elapsed and rounded product duration, clamps bounds",()=>{
    expect(batchProgress(line,[product],90)).toBe(.5);
    expect(batchProgress(line,[product],0)).toBe(0);
    expect(batchProgress(line,[product],180)).toBe(1);
    expect(batchProgress({...line,due:null},[product],90)).toBe(0);
    expect(batchProgress(line,[],90)).toBe(0);
    expect(batchProgress({...line,due:120},[{...product,duration:35}],90)).toBe(.5);
  });
  it("keeps server line count, level, stock and committed WIP distinct",()=>{
    const d=interiorData(company,snapshot);
    expect(d.machines.map(m=>m.line)).toEqual([1,2]);
    expect(d.machines[0]).toMatchObject({level:2,progress:.5,remaining:30,upgrading:true,batch:true});
    expect(d.machines[1]).toMatchObject({batch:false,remaining:null,progress:0});
    expect(d.stock).toBe(25);expect(d.committed).toBe(65);expect(d.capacity).toBe(600);
    expect(d.staff).toEqual({production:6,sales:5,operations:3});
    expect(d.stations).toEqual({production:3,sales:1,operations:2});
    expect(d.pendingExpansion).toBe(3);expect(d.level).toBe(2);
    expect(snapshot.lines?.[0].line).toBe(2); // projected list sorted without mutating snapshot
  });
  it("adds machine positions only when server supplies new lines, handles incomplete snapshot",()=>{
    const d=interiorData(company,{...snapshot,lines:[]});
    expect(d.machines).toHaveLength(0);
    expect(interiorData(company,{...snapshot,lines:undefined,inventory:undefined,workforce:undefined}).committed).toBe(0);
  });
});
describe("room projection and navigation",()=>{
  it("round trips room floor points on desktop and narrow displays",()=>{
    for(const [w,h] of [[1100,480],[340,400]])for(const r of ROOM_INFO){
      const x=r.x+r.w/2,y=r.y+r.d/2;
      const p=floorAt(toScreen(isoInterior(x,y),w,h),w,h);
      expect(p.x).toBeCloseTo(x);expect(p.y).toBeCloseTo(y);
      expect(roomAt(p)).toBe(r.section);
    }
    expect(roomAt({x:5.9,y:5})).toBeNull();
    expect(roomAt({x:-1,y:0})).toBeNull();
  });
});
