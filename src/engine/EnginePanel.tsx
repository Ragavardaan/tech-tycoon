import { useEffect, useState } from "react";
import type { ReactNode } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Profile } from "../auth/model";
import { formatMoney } from "../auth/model";
import { lagTicks, remainingTime, simulatedMonth } from "./model";
import type { EngineSnapshot } from "./model";
import "./engine.css";
import { RehearsalControl } from "../business/BusinessPanel";
import { GameShell } from "../interior/GameShell";
import { isMarketEvent,recoverMarketEvent } from "../market/marketData";
import { MarketAdmin } from "../market/MarketPanel";
import { ownCompany } from "../city/model";



export function EnginePanel({client,profile,accountControls}:{client:SupabaseClient;profile:Profile;accountControls?:ReactNode}) {
  const [snapshot,setSnapshot]=useState<EngineSnapshot|null>(null);
  const [failed,setFailed]=useState(false);
  const [refresh,setRefresh]=useState(0);
  const [refreshing,setRefreshing]=useState(true);
  const reload=()=>{setRefreshing(true);setRefresh(x=>x+1);};
  const sessionId=profile.competition.id;
  const admin=profile.membership.role==="admin";
  const owned=snapshot&&!admin?ownCompany(snapshot.companies,profile.membership.company_id):undefined;
  useEffect(()=>{
    let active=true,busy=false;
    let next:ReturnType<typeof window.setTimeout>|undefined;
    let period=4000;
    let controller:AbortController|undefined;
    const load=async()=>{
      if(!active||busy)return;
      busy=true;
      const request=new AbortController();
      controller=request;
      const timeout=window.setTimeout(()=>request.abort(),10000);
      try {
        const {data,error}=await client.rpc("tt_engine_snapshot",{p_session_id:sessionId}).abortSignal(request.signal);
        if(!active)return;
        if(error||!data)throw new Error("Snapshot unavailable");
        const fresh=data as EngineSnapshot;
        // No extra requests during healthy polling; recovery only on malformed/missing active market.
        if(!admin&&profile.membership.company_id&&fresh.status==="market_event"&&!isMarketEvent(fresh.marketEvent)){
          try{fresh.marketEvent=await recoverMarketEvent(client,sessionId,profile.membership.company_id,request.signal);}
          catch{fresh.marketEvent=null;}
        }
        if(!active)return;
        setSnapshot(fresh);
        period=fresh.status==="running"||fresh.status==="market_event"||fresh.marketEvent?4000:12000;
        setFailed(false);
        setRefreshing(false);
      }catch{
        if(active){setFailed(true);setRefreshing(false);}
      }finally{
        window.clearTimeout(timeout);
        busy=false;
        if(active)next=window.setTimeout(()=>void load(),period);
      }
    };
    void load();
    const focus=()=>{if(busy)return;if(next!==undefined)window.clearTimeout(next);void load();};
    window.addEventListener("focus",focus);
    return ()=>{active=false;controller?.abort();if(next!==undefined)window.clearTimeout(next);window.removeEventListener("focus",focus);};
  },[client,sessionId,refresh,admin,profile.membership.company_id]);
  // Team game and admin dashboard share the same single authoritative snapshot loader.
  if(!admin&&snapshot&&owned)return <GameShell client={client} profile={profile} snapshot={snapshot}
    company={owned} failed={failed} refreshing={refreshing} onRefresh={reload} accountControls={accountControls}/>;
  return <section className="tt-panel engine-panel">
    <div className="engine-top"><div><h2>{admin?"Simulation engine":"Opening your company"}</h2><p>Server-managed clock and company state</p></div>
      <div className="tt-actions"><button className="tt-secondary" type="button" onClick={reload}>Refresh engine</button>{accountControls}</div></div>
    {failed&&<p role="alert" className="tt-error">Engine connection unavailable. Displayed values may be stale. Retrying automatically.</p>}
    {!snapshot ? <p role="status">{failed?"Waiting for a valid server response…":"Connecting to engine…"}</p> : !admin ? <p role="status">Company snapshot unavailable. Refresh access.</p> : <>
      <div className="engine-stats">
        <div><span>Time remaining</span><strong>{remainingTime(snapshot.elapsed)}</strong></div>
        <div><span>Simulated month</span><strong>{simulatedMonth(snapshot.processedTick)} / 18</strong></div>
        <div><span>Processed ticks</span><strong>{snapshot.processedTick} / 180</strong></div>
      </div>
      <p className="engine-status"><strong>{snapshot.status.replaceAll("_"," ")}</strong> · Server snapshot · 4s active / 12s idle.</p>
      {lagTicks(snapshot.elapsed,snapshot.processedTick)>1&&<p role="status">The server is processing delayed ticks. Values will update after catch-up.</p>}
      <div className="tt-table"><table><thead><tr><th>Company</th><th>Revenue</th><th>Expenses</th><th>Profit</th><th>Cash</th><th>Unpaid bills</th><th>Satisfaction</th><th>Efficiency</th></tr></thead>
      <tbody>{snapshot.companies.map(c=><tr key={c.id}><td>{c.name??"Team "+c.slot}</td><td>{formatMoney(c.revenue)}</td><td>{formatMoney(c.expenses)}</td><td>{formatMoney(c.profit)}</td><td>{formatMoney(c.cash)}</td><td>{formatMoney(c.arrears)}</td><td>{c.satisfaction}%</td><td>{(c.efficiency/100).toFixed(1)}%</td></tr>)}</tbody></table></div>
      <MarketAdmin client={client} profile={profile} snapshot={snapshot} blocked={failed||refreshing} onRefresh={reload}/>
      <RehearsalControl client={client} profile={profile} snapshot={snapshot} blocked={failed||refreshing} onRefresh={reload}/>
    </>}
  </section>;
}
