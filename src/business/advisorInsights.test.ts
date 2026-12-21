import { describe, expect, it } from "vitest";
import { companyInsights } from "./advisorInsights";
import type { EngineCompany, EngineSnapshot } from "../engine/model";
const company:EngineCompany={id:"own",slot:1,name:"Test",cash:100000000,profit:0,revenue:0,expenses:0,arrears:0,satisfaction:70,efficiency:0,level:1};
const snapshot:EngineSnapshot={status:"running",elapsed:60,processedTick:2,companies:[company],
  workforce:[{department:"production",count:5},{department:"sales",count:3},{department:"operations",count:2}],
  lines:[{line:1,product:null,enabled:false,target:100,machineLevel:1,batchProduct:null,quantity:null,due:null}],
  inventory:[],workstations:[],levels:[{level:1,name:"Startup",cost:0,duration:0,employeeLimit:14,lines:2,warehouse:300}],
  rules:{hireCost:500000,salary:250000,machineCosts:[],workstationCosts:[],equipmentSeconds:[],loanAmount:0,loanRepayment:0,loanThreshold:0,loanCutoff:0}};
describe("live company advice",()=>{
  it("gives production advice even without a paid offer",()=>expect(companyInsights(snapshot,company).map(a=>a.title)).toContain("Production is stopped"));
  it("prioritizes overdue bills",()=>expect(companyInsights(snapshot,{...company,arrears:100})[0].title).toBe("Unpaid operating bills"));
  it("offers preparation guidance while waiting",()=>expect(companyInsights({...snapshot,status:"waiting"},company)[0].title).toBe("Prepare your opening"));
  it("uses committed stock including current batches",()=>{
    const full={...snapshot,inventory:[{product:"earbuds",quantity:210,sold:0,pricing:"standard"}],lines:[{...snapshot.lines![0],enabled:true,quantity:50,due:90}]};
    expect(companyInsights(full,company).map(a=>a.title)).toContain("Warehouse nearly full");
  });
});
