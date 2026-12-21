import { useEffect,useRef,useState } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Profile } from "../auth/model";
import { formatMoney } from "../auth/model";
import type { EngineCompany,EngineSnapshot,MarketEvent,MarketResult } from "../engine/model";
import "./market.css";
import { marketHint } from "./marketInsights";

type Shared={client:SupabaseClient;profile:Profile;snapshot:EngineSnapshot;onRefresh:()=>void};
function useCountdown(snapshot:EngineSnapshot,event:MarketEvent){
  const [remaining,setRemaining]=useState(Math.max(0,event.deadline-snapshot.elapsed));
  useEffect(()=>{
    const remainingAtSnapshot=Math.max(0,event.deadline-snapshot.elapsed);
    const start=performance.now();
    const update=()=>setRemaining(Math.max(0,remainingAtSnapshot-(snapshot.status==="market_event"?Math.floor((performance.now()-start)/1000):0)));
    update();
    const timer=window.setInterval(update,250);
    return()=>window.clearInterval(timer);
  },[snapshot,event.deadline]);
  return remaining;
}
export function MarketDecision({client,profile,snapshot,event,company,failed,onRefresh}:Shared&{event:MarketEvent;company:EngineCompany;failed:boolean}){
  const left=useCountdown(snapshot,event);
  const [chosen,setChosen]=useState<number|null>(null);
  const [uncertain,setUncertain]=useState<number|null>(null);
  const [confirmed,setConfirmed]=useState<number|null>(null);
  const [busy,setBusy]=useState(false);
  const [message,setMessage]=useState("");
  const running=useRef(false);
  const heading=useRef<HTMLHeadingElement>(null);
  const saved=event.submittedChoice??confirmed;
  const paused=snapshot.status==="paused";
  const locked=failed||paused||left<=0||snapshot.status!=="market_event";
  useEffect(()=>{heading.current?.focus();},[]);
  async function submit(){
    const choice=uncertain??chosen;
    if(choice===null||running.current||saved!==null||locked)return;
    running.current=true;setBusy(true);setMessage("");setUncertain(choice);
    try{
      const controller=new AbortController();
      const timer=window.setTimeout(()=>controller.abort(),8000);
      try{
        const r=await client.rpc("tt_market_submit",{p_session_id:profile.competition.id,p_event_id:event.id,p_choice:choice}).abortSignal(controller.signal);
        if(r.error){
          if(/^(P0001|42501|22[A-Z0-9]{3}|23[A-Z0-9]{3})$/.test(r.error.code??"")){
            setUncertain(null);setMessage(r.error.message);onRefresh();
          }else setMessage("Decision not confirmed. Retry the same choice before the deadline.");
        }else{setConfirmed(choice);setUncertain(null);onRefresh();}
      }finally{window.clearTimeout(timer);}
    }catch{setMessage("Connection interrupted. Retry the same choice before the deadline.");}
    finally{running.current=false;setBusy(false);}
  }
  return <div className="market-overlay">
    <section className="market-dialog" role="dialog" aria-labelledby="market-title">
      <header className="market-head">
        <div><span className="market-kicker">CITY-WIDE MARKET ALERT</span><h2 id="market-title" tabIndex={-1} ref={heading}>{event.title}</h2></div>
        <div className={"market-timer"+(left<=10?" urgent":"")}><strong>{paused?"Ⅱ":left}</strong><span>{paused?"Paused":"seconds"}</span></div>
      </header>
      <p>{event.description}</p>
      <div className="market-info">{saved!==null?"Decision locked. Waiting for the shared deadline.":paused?"Administrator paused the competition. Your remaining time is preserved.":left<=0?"Decision window ended. Waiting for server resolution.":"Choose one response. Normal production and sales continue; manual business controls are paused."}</div>
      <div className="market-advice"><strong>Advisor · decision insight</strong><small>Compare the cost, satisfaction and eligibility of each response. The indicators below use your latest company state; the server evaluates requirements at the shared deadline.</small></div>
      <fieldset className="market-options" disabled={locked||busy||saved!==null||uncertain!==null}>
        <legend className="market-sr">Market options</legend>
        {event.options.map(o=>{const hint=marketHint(o,snapshot,company);return <label key={o.choice} className={"market-option"+((saved??uncertain??chosen)===o.choice?" selected":"")}>
          <input type="radio" name="market-choice" checked={(saved??uncertain??chosen)===o.choice} onChange={()=>setChosen(o.choice)}/>
          <span><strong>{o.label}</strong><small>{o.description}</small>
          {!failed&&<small className={"market-hint"+(hint.met===true?" met":hint.met===false?" unmet":"")}>{hint.text}</small>}</span>
        </label>;})}
      </fieldset>
      {failed&&<p role="alert" className="market-error">Connection unavailable. Reconnect before the server deadline.</p>}
      {message&&<p role="alert" className="market-error">{message}</p>}
      <footer className="market-actions">
        <span>{saved!==null?"✓ Choice recorded": "Unanswered decisions use option 3."}</span>
        <button type="button" className="tt-primary" disabled={locked||busy||saved!==null||(uncertain??chosen)===null} onClick={()=>void submit()}>{saved!==null?"Confirmed":busy?"Submitting…":uncertain!==null?"Retry same decision":"Confirm decision"}</button>
      </footer>
    </section>
  </div>;
}
export function MarketUnavailable({onRefresh,failed}:{onRefresh:()=>void;failed:boolean}){
  return <div className="market-overlay"><section className="market-dialog" role="alert" aria-label="Market announcement unavailable">
    <header className="market-head"><h2>Market decision active</h2></header>
    <p>The server reports a live market event, but the choice details have not arrived. Business controls are locked until the event resolves.</p>
    <p>{failed?"Connection unavailable. Retry when connected.":"Refreshing automatically. If this persists, hard-refresh this browser after confirming the latest deployment."}</p>
    <button className="tt-primary" type="button" onClick={onRefresh}>Refresh market details</button>
  </section></div>;
}
export function MarketIdle({onClose}:{onClose:()=>void}){
  return <aside className="market-receipt" role="status"><div className="market-receipt-head"><strong>No active market situation</strong><button type="button" className="game-mini" aria-label="Close market notice" onClick={onClose}>×</button></div><small>The administrator will broadcast a decision window when a situation begins.</small></aside>;
}
function signedMoney(n:number){return (n>=0?"+":"−")+formatMoney(Math.abs(n));}
export function MarketReceipt({result}: {result:MarketResult}){
  const [dismissed,setDismissed]=useState(false);
  if(dismissed)return null;
  return <aside className="market-receipt" aria-label="Your last market outcome">
    <div className="market-receipt-head"><strong>Market settled · {result.title}</strong><button type="button" className="game-mini" aria-label="Dismiss market result" onClick={()=>setDismissed(true)}>×</button></div>
    <small>{result.timedOut?"Time ran out; default applied.":result.outcome.fallback?"Requirements not met; default applied.":"Your decision was applied."} {result.label}</small>
    <div className="market-receipt-stats"><span>Cash <b>{signedMoney(result.outcome.cashDelta)}</b></span><span>Satisfaction <b>{result.outcome.satisfactionDelta>=0?"+":""}{result.outcome.satisfactionDelta} pts</b></span></div>
  </aside>;
}
export function MarketAdmin({client,profile,snapshot,blocked,onRefresh}:Shared&{blocked:boolean}){
  const [selected,setSelected]=useState("");
  const [confirm,setConfirm]=useState(false);
  const [busy,setBusy]=useState(false);
  const [message,setMessage]=useState("");
  const inFlight=useRef(false);
  const templates=snapshot.marketTemplates??[];
  const template=templates.find(t=>t.id===selected&&!t.used);
  const event=snapshot.marketEvent;
  const launched=templates.filter(t=>t.used).length;
  const canLaunch=!blocked&&!busy&&snapshot.rehearsal&&snapshot.status==="running"&&!event&&snapshot.elapsed<=5340;
  async function trigger(){
    if(!canLaunch||!template||!confirm||inFlight.current)return;
    inFlight.current=true;setBusy(true);setMessage("");
    try{
      const controller=new AbortController();
      const timer=window.setTimeout(()=>controller.abort(),10000);
      try{
        const r=await client.rpc("tt_market_trigger",{p_session_id:profile.competition.id,p_template_id:template.id}).abortSignal(controller.signal);
        if(r.error)setMessage("Launch not confirmed: "+r.error.message+". Refresh before retrying.");
        else{setMessage("Market situation launched.");setSelected("");setConfirm(false);}
      }finally{window.clearTimeout(timer);}
    }catch{setMessage("Connection interrupted. Refresh to verify launch; retrying the same scenario cannot duplicate it.");}
    finally{inFlight.current=false;setBusy(false);onRefresh();}
  }
  return <section className="market-admin">
    <header><h3>Market situations</h3><span>{launched} / {templates.length} used</span></header>
    {event?<><h4>{event.title}</h4><p>{snapshot.status==="paused"?"Paused":"Decision window open"} · {Math.max(0,event.deadline-snapshot.elapsed)}s remaining · {snapshot.marketSubmitted??0}/15 submitted</p><p>All teams share the deadline. Resolution is automatic; no manual winner selection.</p></>:<>
      {!snapshot.rehearsal&&<p>Rehearsal only. Official competition controls arrive in Module 12.</p>}
      <label>Choose unused situation<select value={selected} disabled={!canLaunch} onChange={e=>{setSelected(e.target.value);setConfirm(false);setMessage("");}}><option value="">Select a situation</option>{templates.filter(t=>!t.used).map(t=><option key={t.id} value={t.id}>{t.title}</option>)}</select></label>
      {template&&<div className="market-preview"><p>{template.description}</p>{template.options.map(o=><div key={o.choice}><strong>{o.choice}. {o.label}</strong><small>{o.description}</small></div>)}</div>}
      {template&&<label className="biz-confirm"><input type="checkbox" checked={confirm} onChange={e=>setConfirm(e.target.checked)} disabled={!canLaunch}/>Broadcast to all 15 teams for 60 simulation seconds.</label>}
      <button className="tt-primary" type="button" disabled={!canLaunch||!template||!confirm} onClick={()=>void trigger()}>{busy?"Launching…":"Launch market situation"}</button>
    </>}
    {message&&<p role="status">{message}</p>}
  </section>;
}
