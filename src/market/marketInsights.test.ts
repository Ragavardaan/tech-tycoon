import { describe, expect, it } from "vitest";
import { isMarketEvent } from "./marketData";
import { marketHint } from "./marketInsights";
import type { EngineCompany,EngineSnapshot } from "../engine/model";
const company:EngineCompany={id:"own",slot:1,name:"Test",cash:10000000,profit:0,revenue:0,expenses:0,arrears:0,satisfaction:70,efficiency:8800,level:1};
const snapshot:EngineSnapshot={status:"market_event",elapsed:120,processedTick:4,companies:[company],workforce:[{department:"sales",count:3}]};
const event={id:"event",title:"Trade expo",description:"Choose a response",start:120,deadline:180,submittedChoice:null,options:[1,2,3].map(choice=>({choice,label:"Option "+choice,description:"Description"}))};
describe("market display recovery",()=>{
  it("accepts a complete event",()=>expect(isMarketEvent(event)).toBe(true));
  it("rejects missing event, duplicate choices and invalid deadline",()=>{
    expect(isMarketEvent(null)).toBe(false);
    expect(isMarketEvent({...event,options:[event.options[0],event.options[0],event.options[2]]})).toBe(false);
    expect(isMarketEvent({...event,deadline:181})).toBe(false);
  });
  it("checks paid response using paise and arrears",()=>{
    const option={choice:1,label:"Booth",description:"Pay ₹30,000 (requires available cash and no unpaid operating bills)."};
    expect(marketHint(option,snapshot,company).met).toBe(true);
    expect(marketHint(option,snapshot,{...company,cash:2999999}).met).toBe(false);
    expect(marketHint(option,snapshot,{...company,arrears:1}).met).toBe(false);
  });
  it("checks actual company level and efficiency units",()=>{
    expect(marketHint({choice:2,label:"Grant",description:"Requires company level ≥ 2 at resolution."},snapshot,company).met).toBe(false);
    expect(marketHint({choice:2,label:"Grant",description:"Requires efficiency ≥ 75% at resolution."},snapshot,company).met).toBe(true);
  });
});
