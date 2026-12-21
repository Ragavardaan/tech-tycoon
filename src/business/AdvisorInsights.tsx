import type { EngineCompany,EngineSnapshot } from "../engine/model";
import { companyInsights } from "./advisorInsights";
import "./advisor-insights.css";

export function AdvisorInsights({snapshot,company,blocked}:{snapshot:EngineSnapshot;company:EngineCompany;blocked:boolean}){
  const advice=blocked?[]:companyInsights(snapshot,company);
  return <aside className="advisor-insights" aria-label="Live company insights">
    <div className="advisor-insights-head"><strong>Company insights</strong><span>{blocked?"Awaiting data":"Based on latest snapshot"}</span></div>
    {advice.length?<><div className="advisor-insight"><b>{advice[0].title}</b><p>{advice[0].detail}</p></div>
      {advice.length>1&&<details><summary>More insights ({advice.length-1})</summary>{advice.slice(1).map(a=><div className="advisor-insight" key={a.title}><b>{a.title}</b><p>{a.detail}</p></div>)}</details>}</>:
      <p>{blocked?"Refresh the game to get current insights.":"Company information is not available yet."}</p>}
  </aside>;
}
