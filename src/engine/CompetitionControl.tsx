import {useEffect,useState} from "react";
import type {SupabaseClient} from "@supabase/supabase-js";
import type {Profile} from "../auth/model";
import type {EngineSnapshot} from "./model";
import {gameDuration} from "./model";
import {useCommand} from "../business/useCommand";
import "./competition-control.css";

export function CompetitionControl({client,profile,snapshot,blocked,onRefresh}:{client:SupabaseClient;profile:Profile;snapshot:EngineSnapshot;blocked:boolean;onRefresh:()=>void}){
  const cmd=useCommand(client,profile.competition.id,profile.userId,true,onRefresh);
  const duration=gameDuration(snapshot)/60;
  const [minutes,setMinutes]=useState(String(duration));
  const [confirm,setConfirm]=useState<"start"|"finish"|null>(null);
  const total=snapshot.companies.length;
  const registered=snapshot.companies.filter(c=>c.name!==null).length;
  const waiting=snapshot.status==="waiting";
  const paused=snapshot.status==="paused";
  const active=snapshot.status==="running"||snapshot.status==="market_event";
  const disabled=blocked||cmd.busy||!!cmd.pending;
  const valid=Number.isInteger(Number(minutes))&&Number(minutes)>=15&&Number(minutes)<=120&&Number(minutes)%5===0;
  useEffect(()=>{setMinutes(String(duration));},[duration]);
  useEffect(()=>{setConfirm(null);},[snapshot.status,duration,total,registered]);
  const mode=snapshot.rehearsal?"Development rehearsal":"Official competition";
  return <section className="competition-control">
    <header><div><h3>Administrator controls</h3><p>{mode}</p></div><strong>{registered}/{total} registered</strong></header>
    <div className="competition-settings">
      <article><h4>Competition duration</h4>
        <label>Active minutes <select value={minutes} disabled={!waiting||disabled} onChange={e=>{setMinutes(e.target.value);setConfirm(null);}}>
          {Array.from({length:22},(_,i)=>15+i*5).map(n=><option key={n} value={n}>{n} minutes</option>)}
        </select></label>
        <p>{valid?Number(minutes)/5:duration/5} simulated months · {valid?Number(minutes)*2:duration*2} ticks</p>
        <button type="button" className="tt-secondary" disabled={!waiting||disabled||!valid||Number(minutes)===duration} onClick={()=>void cmd.send("duration:"+minutes)}>Save duration</button>
      </article>
      <article><h4>Team capacity</h4><strong>{total} / 17 slots</strong>
        <p>{total<17?"Extra accounts must already exist and be confirmed in Supabase Auth.":"Maximum team capacity reached."}</p>
        {total<17&&<button type="button" className="tt-secondary" disabled={!waiting||disabled} onClick={()=>{if(window.confirm("Add team"+(total+1)+" with equal initial resources? The slot cannot be removed from this session."))void cmd.send("add_team"+(total+1));}}>Add Team {total+1}</button>}
      </article>
    </div>
    {!waiting&&<p>Duration and team slots are locked after start.</p>}
    <p>Scheduler: <strong>{snapshot.schedulerActive?"Active":"Inactive"}</strong>{!snapshot.schedulerActive&&" · Enable the existing 30-second Cron job in Supabase before starting or resuming."}</p>
    {waiting&&registered!==total&&<p>Every assigned team must register its company name before the competition can start.</p>}
    {waiting&&<label className="biz-confirm"><input type="checkbox" checked={confirm==="start"} disabled={disabled} onChange={e=>setConfirm(e.target.checked?"start":null)}/>Confirm {snapshot.rehearsal?"rehearsal":"official competition"} start for {total} teams, {duration} minutes.</label>}
    {paused&&!snapshot.marketEvent&&snapshot.processedTick>0&&<label className="biz-confirm"><input type="checkbox" checked={confirm==="finish"} disabled={disabled} onChange={e=>setConfirm(e.target.checked?"finish":null)}/>End early at the paused state. No remaining ticks will be simulated; results are not yet published.</label>}
    <div className="biz-buttons">
      {waiting&&<button className="tt-primary" type="button" disabled={disabled||!snapshot.schedulerActive||registered!==total||confirm!=="start"||Number(minutes)!==duration} onClick={()=>void cmd.send("start")}>Start {snapshot.rehearsal?"rehearsal":"competition"}</button>}
      {active&&<button className="tt-secondary" type="button" disabled={disabled} onClick={()=>void cmd.send("pause")}>Pause competition</button>}
      {paused&&<><button className="tt-primary" type="button" disabled={disabled||!snapshot.schedulerActive} onClick={()=>void cmd.send("resume")}>Resume competition</button>
        <button className="tt-secondary competition-finish" type="button" disabled={disabled||!!snapshot.marketEvent||snapshot.processedTick===0||confirm!=="finish"} onClick={()=>void cmd.send("finish")}>End competition early</button></>}
    </div>
    {paused&&snapshot.marketEvent&&<p>Resume and let the open market situation settle before ending early.</p>}
    {(snapshot.status==="finished"||snapshot.status==="results_published")&&<p>Competition ended at tick {snapshot.processedTick}/{duration*2}. Final evaluation and publication are handled in Module 13.</p>}
    {cmd.message&&<p role="status" className={cmd.error?"tt-error":"tt-good"}>{cmd.message}</p>}
    {cmd.pending&&<div><p>Unconfirmed command: {cmd.pending.action}. Retry the same request to determine its outcome.</p><button className="tt-secondary" type="button" disabled={cmd.busy||blocked} onClick={cmd.retry}>Retry same request</button></div>}
  </section>;
}
