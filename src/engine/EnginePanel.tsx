import { useCallback, useEffect, useRef, useState } from "react";
import type { ReactNode } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Profile } from "../auth/model";
import { formatMoney } from "../auth/model";
import { lagTicks, simulatedMonth, gameDuration } from "./model";
import type { EngineSnapshot } from "./model";
import "./engine.css";
import { CompetitionControl } from "./CompetitionControl";
import { GameShell } from "../interior/GameShell";
import { isMarketEvent,recoverMarketEvent } from "../market/marketData";
import { MarketAdmin } from "../market/MarketPanel";
import { ownCompany } from "../city/model";
import { mergeSync,pollDelay,FULL_REFRESH_MS } from "./sync";
import { SyncClock } from "./SyncClock";



export function EnginePanel({client,profile,accountControls}:{client:SupabaseClient;profile:Profile;accountControls?:ReactNode}) {
  const [snapshot,setSnapshot]=useState<EngineSnapshot|null>(null);
  const [failed,setFailed]=useState(false);
  const [refreshing,setRefreshing]=useState(true);
  const [stats,setStats]=useState({full:0,light:0,bytes:0});
  const trigger=useRef<()=>void>(()=>{});
  const reload=useCallback(()=>trigger.current(),[]);
  const sessionId=profile.competition.id;
  const admin=profile.membership.role==="admin";
  const companyId=profile.membership.company_id;
  const owned=snapshot&&!admin?ownCompany(snapshot.companies,companyId):undefined;
  useEffect(()=>{
    let active=true,busy=false,queued=false,failures=0;
    let cached:EngineSnapshot|null=null,revision:string|null=null,lastFull=0;
    let next:ReturnType<typeof window.setTimeout>|undefined;
    let controller:AbortController|undefined,lastStart=-Infinity;
    setSnapshot(null);setFailed(false);setRefreshing(true);setStats({full:0,light:0,bytes:0});
    function cancelTimer(){if(next!==undefined){window.clearTimeout(next);next=undefined;}}
    function schedule(ms:number){cancelTimer();if(active&&navigator.onLine)next=window.setTimeout(()=>void load(),ms);}
    async function load(force=false){
      if(!active)return;
      if(!navigator.onLine){setFailed(true);setRefreshing(false);return;}
      if(busy){if(force)queued=true;return;}
      cancelTimer();queued=false;busy=true;lastStart=performance.now();
      const request=new AbortController();controller=request;
      const timeout=window.setTimeout(()=>request.abort(),10000);
      try{
        const token=force||!cached||!revision||lastStart-lastFull>=FULL_REFRESH_MS?null:revision;
        const {data,error}=await client.rpc("tt_sync_snapshot",{p_session_id:sessionId,p_revision:token}).abortSignal(request.signal);
        if(!active)return;
        if(error||!data||request.signal.aborted||!navigator.onLine)throw new Error("Sync unavailable");
        const ended=performance.now();
        const merged=mergeSync(data,cached,token,lastStart+Math.min(1000,(ended-lastStart)/2));
        const fresh=merged.snapshot;
        if(!admin&&companyId&&fresh.status==="market_event"&&!isMarketEvent(fresh.marketEvent)){
          try{fresh.marketEvent=await recoverMarketEvent(client,sessionId,companyId,request.signal);}
          catch{fresh.marketEvent=null;}
        }
        if(!active)return;
        if(request.signal.aborted||!navigator.onLine)throw new Error("Sync interrupted");
        cached=fresh;
        revision=!admin&&fresh.status==="market_event"&&!isMarketEvent(fresh.marketEvent)?null:merged.revision;
        if(merged.full)lastFull=ended;
        failures=0;setSnapshot(fresh);setFailed(false);
        if(!queued)setRefreshing(false);
        // Per-tab application JSON bytes only; not a provider billing meter.
        const bytes=new TextEncoder().encode(JSON.stringify(data)).length;
        setStats(v=>({full:v.full+Number(merged.full),light:v.light+Number(!merged.full),bytes:v.bytes+bytes}));
      }catch{
        if(active){failures++;revision=null;setFailed(true);if(!queued)setRefreshing(false);}
      }finally{
        window.clearTimeout(timeout);busy=false;controller=undefined;
        if(active){
          if(queued&&navigator.onLine){queued=false;void load(true);}
          else schedule(pollDelay(cached?.status,document.hidden,failures,Math.random()*500));
        }
      }
    }
    function refresh(){if(!active)return;setRefreshing(true);if(!navigator.onLine){setFailed(true);setRefreshing(false);return;}void load(true);}
    trigger.current=refresh;
    const focus=()=>{if(!document.hidden&&!busy&&performance.now()-lastStart>1000)void load();};
    const visibility=()=>{if(document.hidden){if(!busy)schedule(pollDelay(cached?.status,true,failures));}else focus();};
    const offline=()=>{queued=false;cancelTimer();controller?.abort();setFailed(true);setRefreshing(false);};
    const online=()=>refresh();
    void load(true);
    window.addEventListener("focus",focus);window.addEventListener("online",online);window.addEventListener("offline",offline);
    document.addEventListener("visibilitychange",visibility);
    return ()=>{active=false;cancelTimer();controller?.abort();trigger.current=()=>{};
      window.removeEventListener("focus",focus);window.removeEventListener("online",online);window.removeEventListener("offline",offline);
      document.removeEventListener("visibilitychange",visibility);};
  },[client,sessionId,admin,companyId,profile.userId]);
  // Team game and admin dashboard share the same single authoritative snapshot loader.
  if(!admin&&snapshot&&owned)return <GameShell client={client} profile={profile} snapshot={snapshot}
    company={owned} failed={failed} refreshing={refreshing} onRefresh={reload} accountControls={accountControls}/>;
  return <section className="tt-panel engine-panel">
    <div className="engine-top"><div><h2>{admin?"Simulation engine":"Opening your company"}</h2><p>Server-managed clock and company state</p></div>
      <div className="tt-actions"><button className="tt-secondary" type="button" onClick={reload}>Refresh engine</button>{accountControls}</div></div>
    {failed&&<p role="alert" className="tt-error">Engine connection unavailable. Displayed values may be stale. Retrying automatically.</p>}
    {!snapshot ? <p role="status">{failed?"Waiting for a valid server response…":"Connecting to engine…"}</p> : !admin ? <p role="status">Company snapshot unavailable. Refresh access.</p> : <>
      <div className="engine-stats">
        <div><span>Time remaining</span><strong><SyncClock snapshot={snapshot} stale={failed||refreshing}/></strong></div>
        <div><span>Simulated month</span><strong>{simulatedMonth(snapshot.processedTick,gameDuration(snapshot))} / {gameDuration(snapshot)/300}</strong></div>
        <div><span>Processed ticks</span><strong>{snapshot.processedTick} / {gameDuration(snapshot)/30}</strong></div>
      </div>
      <p className="engine-status"><strong>{snapshot.status.replaceAll("_"," ")}</strong> · Module 12 · Conditional sync · 4s active / 8s idle / 12s hidden.</p>
      <p className="engine-status">This tab: {stats.full} full / {stats.light} lightweight responses · {(stats.bytes/1024).toFixed(1)} KiB JSON (excludes headers and other requests).</p>
      {lagTicks(snapshot.elapsed,snapshot.processedTick,gameDuration(snapshot))>1&&<p role="status">The server is processing delayed ticks. Values will update after catch-up.</p>}
      <CompetitionControl client={client} profile={profile} snapshot={snapshot} blocked={failed||refreshing} onRefresh={reload}/>
      <div className="tt-table"><table><thead><tr><th>Slot</th><th>Company</th><th>Registration</th><th>Revenue</th><th>Expenses</th><th>Profit</th><th>Cash</th><th>Unpaid bills</th><th>Satisfaction</th><th>Efficiency</th></tr></thead>
      <tbody>{snapshot.companies.map(c=><tr key={c.id}><td>{c.slot}</td><td>{c.name??"Team "+c.slot}</td><td>{c.name?"Registered":"Waiting"}</td><td>{formatMoney(c.revenue)}</td><td>{formatMoney(c.expenses)}</td><td>{formatMoney(c.profit)}</td><td>{formatMoney(c.cash)}</td><td>{formatMoney(c.arrears)}</td><td>{c.satisfaction}%</td><td>{(c.efficiency/100).toFixed(1)}%</td></tr>)}</tbody></table></div>
      <MarketAdmin client={client} profile={profile} snapshot={snapshot} blocked={failed||refreshing} onRefresh={reload}/>
    </>}
  </section>;
}
