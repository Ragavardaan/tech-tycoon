import type { EngineCompany, EngineSnapshot, ResearchType } from "../engine/model";
import type { Command } from "./useCommand";
import { formatMoney } from "../auth/model";

const research:Record<ResearchType,{title:string;effect:string}>={
  manufacturing_optimization:{title:"Manufacturing optimization",effect:"10% lower unit manufacturing cost"},
  product_innovation:{title:"Product innovation",effect:"10% higher product demand"},
  production_automation:{title:"Production automation",effect:"20% larger nominal production batches"}
};
export function AdvisorPanel({snapshot,company,disabled,cmd}:{snapshot:EngineSnapshot;company:EngineCompany;disabled:boolean;cmd:Command}){
  const offer=snapshot.advisorOffer;
  const name=(id:string)=>snapshot.products?.find(p=>p.id===id)?.name??id;
  const open=offer&&offer.expires>snapshot.elapsed?offer:null;
  const remaining=open?Math.max(0,open.expires-snapshot.elapsed):0;
  const active=snapshot.advisorMarketing??[];
  const completed=snapshot.advisorResearch??[];
  return <div className="advisor-panel">
    <div className="advisor-intro">
      <span className="advisor-avatar" aria-hidden="true">✦</span>
      <div><h3>Your business advisor</h3><p>Optional product-specific marketing and research. Decide based on your stock, demand and available cash.</p></div>
    </div>
    {snapshot.advisorOffer===undefined?<p className="biz-note">Advisor data unavailable. Check that Module 9 SQL is installed and refresh.</p>:
    open?<article className="biz-card advisor-offer">
      <div className="biz-heading"><span className="biz-chip">{open.kind==="marketing"?"Marketing opportunity":"Research opportunity"}</span><strong>{remaining}s left</strong></div>
      <progress max={120} value={Math.min(120,remaining)} aria-label="Offer time remaining"/>
      <h2>{open.kind==="marketing"?"Product marketing campaign":open.researchType?research[open.researchType].title:"Research"}</h2>
      <p className="advisor-product">{name(open.product)}</p>
      <div className="advisor-benefit">{open.kind==="marketing"?"+25% product demand for 4 minutes":open.researchType?research[open.researchType].effect:"Permanent product improvement"}</div>
      <p>{open.kind==="marketing"?"Starts at the next simulation tick. Higher demand does not guarantee extra sales.":"Permanent for this product throughout the remainder of this competition."}</p>
      <div className="biz-heading"><span>Investment</span><strong>{formatMoney(open.cost)}</strong></div>
      {company.cash<open.cost&&<p className="biz-note">Insufficient cash to accept this offer.</p>}
      {company.arrears>0&&<p className="biz-note">Clear unpaid operating bills before investing.</p>}
      <div className="biz-buttons">
        <button type="button" className="tt-primary" disabled={disabled||company.cash<open.cost||company.arrears>0}
          onClick={()=>void cmd.send("accept_offer",{offer:open.id})}>Accept · {formatMoney(open.cost)}</button>
        <button type="button" className="tt-secondary" disabled={disabled} onClick={()=>void cmd.send("decline_offer",{offer:open.id})}>Decline · Free</button>
      </div>
      <small>Skipping or declining has no penalty. Time shown at the last server refresh.</small>
    </article>:<article className="biz-card"><h3>No pending offer</h3><p>{snapshot.status==="waiting"?"Opportunities begin after the competition starts.":"Check back when the advisor has a new opportunity."} Offers normally arrive every 6–8 game minutes.</p></article>}
    <div className="biz-grid advisor-effects">
      <article className="biz-card"><h3>Marketing campaigns</h3>
        {active.length?active.map((a,i)=><p key={a.product+":"+a.start+":"+i}><strong>{name(a.product)}</strong> · +25% demand · {a.start>snapshot.elapsed?"Starts in "+(a.start-snapshot.elapsed)+"s":Math.max(0,a.end-snapshot.elapsed)+"s remaining"}</p>):<p>No active campaigns.</p>}
      </article>
      <article className="biz-card"><h3>Completed research</h3>
        {completed.length?completed.map(a=><p key={a.product+":"+a.type}><strong>{name(a.product)}</strong> · {research[a.type].effect}</p>):<p>No completed research.</p>}
      </article>
    </div>
  </div>;
}
