import { useEffect, useState } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Profile } from "../auth/model";
import { formatMoney } from "../auth/model";
import { lagTicks, remainingTime, simulatedMonth } from "./model";
import type { EngineSnapshot } from "./model";
import "./engine.css";
import { BusinessPanel, RehearsalControl } from "../business/BusinessPanel";
import { CityPanel } from "../city/CityPanel";
import { ownCompany } from "../city/model";



export function EnginePanel({client,profile}:{client:SupabaseClient;profile:Profile}) {
  const [snapshot,setSnapshot]=useState<EngineSnapshot|null>(null);
  const [failed,setFailed]=useState(false);
  const [refresh,setRefresh]=useState(0);
  const [refreshing,setRefreshing]=useState(true);
  const reload=()=>{setRefreshing(true);setRefresh(x=>x+1);};
  const sessionId=profile.competition.id;
  const admin=profile.membership.role==="admin";
  // The city is an optional view of the existing authoritative snapshot.
  // Businesses open by default while running; registered teams see the city in the lobby.
  const [view,setView]=useState<"business"|"city">(()=>!admin&&profile.competition.status==="waiting"&&
    !!profile.companies.find(c=>c.id===profile.membership.company_id)?.name?"city":"business");
  const owned=snapshot&&!admin?ownCompany(snapshot.companies,profile.membership.company_id):undefined;
  const showCity=view==="city"&&!!owned;
  useEffect(()=>{
    let active=true,busy=false;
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
        setSnapshot(data as EngineSnapshot);
        setFailed(false);
        setRefreshing(false);
      }catch{
        if(active)setFailed(true);
      }finally{
        window.clearTimeout(timeout);
        busy=false;
      }
    };
    void load();
    const timer=window.setInterval(()=>void load(),12000);
    const focus=()=>void load();
    window.addEventListener("focus",focus);
    return ()=>{active=false;controller?.abort();window.clearInterval(timer);window.removeEventListener("focus",focus);};
  },[client,sessionId,refresh]);
  return <section className="tt-panel engine-panel">
    <div className="engine-top"><div><h2>Simulation engine</h2><p>Server-managed clock and company state</p></div>
      <button className="tt-secondary" type="button" onClick={reload}>Refresh engine</button></div>
    {failed&&<p role="alert" className="tt-error">Engine connection unavailable. Displayed values may be stale. Retrying automatically.</p>}
    {!snapshot ? <p role="status">{failed?"Waiting for a valid server response…":"Connecting to engine…"}</p> : <>
      <div className="engine-stats">
        <div><span>Time remaining</span><strong>{remainingTime(snapshot.elapsed)}</strong></div>
        <div><span>Simulated month</span><strong>{simulatedMonth(snapshot.processedTick)} / 18</strong></div>
        <div><span>Processed ticks</span><strong>{snapshot.processedTick} / 180</strong></div>
      </div>
      <p className="engine-status"><strong>{snapshot.status.replaceAll("_"," ")}</strong> · Server snapshot, refreshed every 12 seconds.</p>
      {lagTicks(snapshot.elapsed,snapshot.processedTick)>1&&<p role="status">The server is processing delayed ticks. Values will update after catch-up.</p>}

      {!admin&&owned&&<nav className="city-nav" aria-label="Company view">
        <button type="button" aria-pressed={showCity} onClick={()=>setView("city")}>City map</button>
        <button type="button" aria-pressed={!showCity} onClick={()=>setView("business")}>Business dashboard</button>
      </nav>}
      {showCity&&owned&&<CityPanel company={owned} snapshot={snapshot} stale={failed||refreshing} onEnter={()=>setView("business")}/>}
      <div className="city-business" hidden={showCity}>
      <div className="tt-table"><table><thead><tr>{admin&&<th>Company</th>}<th>Revenue</th><th>Expenses</th><th>Profit</th><th>Cash</th><th>Unpaid bills</th><th>Satisfaction</th><th>Efficiency</th></tr></thead>
      <tbody>{snapshot.companies.map(c=><tr key={c.id}>{admin&&<td>{c.name??"Team "+c.slot}</td>}<td>{formatMoney(c.revenue)}</td><td>{formatMoney(c.expenses)}</td><td>{formatMoney(c.profit)}</td><td>{formatMoney(c.cash)}</td><td>{formatMoney(c.arrears)}</td><td>{c.satisfaction}%</td><td>{(c.efficiency/100).toFixed(1)}%</td></tr>)}</tbody></table></div>
      {admin?<RehearsalControl client={client} profile={profile} snapshot={snapshot} blocked={failed||refreshing} onRefresh={reload}/>:
        <BusinessPanel client={client} profile={profile} snapshot={snapshot} blocked={failed||refreshing||lagTicks(snapshot.elapsed,snapshot.processedTick)>20} onRefresh={reload}/>}
      </div>
    </>}
  </section>;
}
