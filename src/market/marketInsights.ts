import type { EngineCompany,EngineSnapshot,MarketOption } from "../engine/model";
import { formatMoney } from "../auth/model";

// Examine only the currently announced public option text and the team's own snapshot.
// Never load future scenarios or decide eligibility for the backend.
export function marketHint(option:MarketOption,s:EngineSnapshot,c:EngineCompany):{text:string;met:boolean|null}{
  const fee=option.description.match(/Pay ₹([\d,]+)(?:\s|\()/);
  if(fee){
    const amount=Number(fee[1].replaceAll(",",""))*100;
    if(c.arrears>0)return {text:"Unpaid operating bills currently block this paid response.",met:false};
    if(c.cash<amount)return {text:"Current cash is below the stated "+formatMoney(amount)+" cost.",met:false};
    return {text:"Current cash covers this cost and operating bills are clear.",met:true};
  }
  const condition=option.description.match(/Requires (.+?) ≥ (\d+)(%?) at resolution\./);
  if(condition){
    const [,,limit,percent]=condition;
    const metric=condition[1],threshold=Number(limit);
    const staff=(department:string)=>s.workforce?.find(w=>w.department===department)?.count;
    const station=(department:string)=>s.workstations?.find(w=>w.department===department)?.level;
    const values:Record<string,number|undefined>={
      "sales employees":staff("sales"),"operations employees":staff("operations"),"production employees":staff("production"),
      "company level":c.level,"efficiency":c.efficiency/100,"satisfaction":c.satisfaction,
      "completed research projects":s.advisorResearch?.length,
      "operations workstation level":station("operations"),"production workstation level":station("production"),
      "finished stock units":s.inventory?.reduce((n,i)=>n+i.quantity,0),
      "total employees":s.workforce?.reduce((n,w)=>n+w.count,0)
    };
    const current=values[metric];
    if(current===undefined||!Number.isFinite(current))return {text:"Check the stated requirement; current metric is unavailable.",met:null};
    return {text:metric.charAt(0).toUpperCase()+metric.slice(1)+": "+current+percent+"; requires "+threshold+percent+". "+(current>=threshold?"Requirement currently met.":"Requirement currently not met."),met:current>=threshold};
  }
  if(option.choice===3)return {text:"No cash cost; default if no response is confirmed.",met:null};
  return {text:"Review the stated requirements and trade-offs.",met:null};
}
