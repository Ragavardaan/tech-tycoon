import type { EngineCompany, EngineSnapshot, ResearchType } from "../engine/model";
import type { Command } from "./useCommand";
import { formatMoney } from "../auth/model";
import "./AdvisorPanel.css";

const research:Record<ResearchType,{title:string;effect:string;dialogue:string}>={
  manufacturing_optimization:{title:"Manufacturing optimization",effect:"10% lower manufacturing cost",dialogue:"We can reduce the unit manufacturing cost for"},
  product_innovation:{title:"Product innovation",effect:"10% higher product demand",dialogue:"We can improve the market demand for"},
  production_automation:{title:"Production automation",effect:"20% larger nominal production batches",dialogue:"We can increase the nominal production batch size for"}
};

export function AdvisorPanel({snapshot,company,blocked,disabled,cmd,onClose}:{snapshot:EngineSnapshot;company:EngineCompany;blocked:boolean;disabled:boolean;cmd:Command;onClose:()=>void}){
  const offer=snapshot.advisorOffer;
  const name=(id:string)=>snapshot.products?.find(p=>p.id===id)?.name??id;
  const open=offer&&offer.expires>snapshot.elapsed?offer:null;
  const remaining=open?Math.max(0,open.expires-snapshot.elapsed):0;
  const active=snapshot.advisorMarketing??[];
  const completed=snapshot.advisorResearch??[];
  const unaffordable=!!open&&company.cash<open.cost;
  const arrears=company.arrears>0;
  const unavailable=blocked||snapshot.advisorOffer===undefined;
  const expression=unavailable||unaffordable||arrears||snapshot.status==="paused"||snapshot.status==="market_event"?"concerned":
    open||active.length>0||completed.length>0?"excited":"friendly";
  const locked= snapshot.status!=="running"||snapshot.elapsed>=(snapshot.durationSeconds??5400);
  const offerResearch=open?.researchType?research[open.researchType]:null;
  const title=unavailable?"Let's check your connection.":open?"I have a new opportunity!":snapshot.status==="waiting"?
    "Welcome to your company!":snapshot.status==="finished"||snapshot.status==="results_published"?"Well done on completing the competition!":
    active.length||completed.length?"Your investments are in place.":"I'm keeping an eye on the market.";
  return <div className="mira-panel">
    <div className="mira-conversation">
      <div className="mira-character">
        <div className={"mira-portrait mira-"+expression} role="img" aria-label={"Mira, your business advisor, "+expression}/>
        <div className="mira-name"><div className="mira-name-text"><strong>Mira</strong><span>Business advisor</span></div><button type="button" className="mira-close" aria-label="Close business advisor" title="Close advisor" onClick={onClose}>×</button></div>
      </div>
      <article className="mira-bubble" aria-label="Advisor dialogue">
        <h3>{title}</h3>
        {unavailable?<p>{blocked?"I'm waiting for the latest confirmed server state. You can refresh and try again.":"Advisor data is unavailable. Check Module 9 SQL and refresh."}</p>:
          open?<><p>{open.kind==="marketing"?<>Let's promote <strong>{name(open.product)}</strong>. I can arrange a campaign that increases demand for the next four minutes.</>:
            <>{offerResearch?.dialogue??"We can improve"} <strong>{name(open.product)}</strong> for the rest of the competition.</>}</p>
            <div className="mira-offer">
              <div className="mira-offer-head"><span>{open.kind==="marketing"?"Marketing campaign":offerResearch?.title??"Research"}</span><strong>{remaining}s left</strong></div>
              <progress max={120} value={Math.min(120,remaining)} aria-label="Offer time remaining"/>
              <div className="mira-benefit">{open.kind==="marketing"?"+25% demand · 4 minutes":offerResearch?.effect??"Permanent product improvement"}</div>
              <div className="mira-price"><span>Investment</span><strong>{formatMoney(open.cost)}</strong></div>
              {open.kind==="marketing"&&<small>Starts at the next simulation tick. Higher demand does not guarantee extra sales.</small>}
            </div>
            {unaffordable&&<p className="mira-warning">We don't have enough cash for this offer.</p>}
            {arrears&&<p className="mira-warning">Clear unpaid operating bills before investing.</p>}
            {locked&&<p className="mira-warning">Decisions are unavailable while the competition is {snapshot.status.replaceAll("_"," ")}.</p>}
            <div className="mira-buttons">
              <button type="button" className="tt-primary" disabled={disabled||unaffordable||arrears} onClick={()=>void cmd.send("accept_offer",{offer:open.id})}>Accept · {formatMoney(open.cost)}</button>
              <button type="button" className="tt-secondary" disabled={disabled} onClick={()=>void cmd.send("decline_offer",{offer:open.id})}>Decline · Free</button>
            </div>
            <small>No penalty for skipping or declining. Timer uses the last confirmed server update.</small>
          </>:<p>{snapshot.status==="waiting"?"I'm Mira. I'll bring you marketing and research opportunities once the competition starts. Watch for my offers every 6–8 game minutes.":
          snapshot.status==="paused"?"The competition is paused. We'll continue when the administrator resumes it.":
          snapshot.status==="market_event"?"A market situation is underway. I'll look for new opportunities after the decision window.":
          snapshot.status==="finished"||snapshot.status==="results_published"?"New opportunities are now closed. You can review your campaigns and research below.":
          "There are no new offers right now. I'll let you know when another opportunity comes up."}</p>}
        <details className="mira-effects">
          <summary>Campaigns & research <span>{active.length+completed.length}</span></summary>
          <div className="mira-effect-group"><h4>Marketing campaigns</h4>
            {active.length?active.map((a,i)=><p key={a.product+":"+a.start+":"+i}><strong>{name(a.product)}</strong> · +25% demand · {a.start>snapshot.elapsed?"Starts in "+(a.start-snapshot.elapsed)+"s":Math.max(0,a.end-snapshot.elapsed)+"s remaining"}</p>):<p>No active campaigns.</p>}
          </div>
          <div className="mira-effect-group"><h4>Completed research</h4>
            {completed.length?completed.map(a=><p key={a.product+":"+a.type}><strong>{name(a.product)}</strong> · {research[a.type].effect}</p>):<p>No completed research.</p>}
          </div>
        </details>
      </article>
    </div>
  </div>;
}
