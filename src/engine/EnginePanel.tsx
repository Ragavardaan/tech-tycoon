import { useEffect, useState } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Profile } from "../auth/model";
import { formatMoney } from "../auth/model";
import { lagTicks, remainingTime, simulatedMonth } from "./model";
import type { EngineSnapshot } from "./model";
import "./engine.css";

const productNames:Record<string,string>={earbuds:"Earbuds",smartwatch:"Smartwatch",smartphone:"Smartphone",tablet:"Tablet",laptop:"Laptop"};

export function EnginePanel({client,profile}:{client:SupabaseClient;profile:Profile}) {
  const [snapshot,setSnapshot]=useState<EngineSnapshot|null>(null);
  const [failed,setFailed]=useState(false);
  const [refresh,setRefresh]=useState(0);
  const sessionId=profile.competition.id;
  const admin=profile.membership.role==="admin";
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
      <button className="tt-secondary" type="button" onClick={()=>setRefresh(x=>x+1)}>Refresh engine</button></div>
    {failed&&<p role="alert" className="tt-error">Engine connection unavailable. Displayed values may be stale. Retrying automatically.</p>}
    {!snapshot ? <p role="status">{failed?"Waiting for a valid server response…":"Connecting to engine…"}</p> : <>
      <div className="engine-stats">
        <div><span>Time remaining</span><strong>{remainingTime(snapshot.elapsed)}</strong></div>
        <div><span>Simulated month</span><strong>{simulatedMonth(snapshot.processedTick)} / 18</strong></div>
        <div><span>Processed ticks</span><strong>{snapshot.processedTick} / 180</strong></div>
      </div>
      <p className="engine-status"><strong>{snapshot.status.replaceAll("_"," ")}</strong> · Server snapshot, refreshed every 12 seconds.</p>
      {lagTicks(snapshot.elapsed,snapshot.processedTick)>1&&<p role="status">The server is processing delayed ticks. Values will update after catch-up.</p>}
      {admin&&snapshot.status==="waiting"&&<p>Start controls will be enabled once team business actions are implemented. The waiting competition is not consumed by this screen.</p>}
      <div className="tt-table"><table><thead><tr>{admin&&<th>Company</th>}<th>Revenue</th><th>Expenses</th><th>Profit</th><th>Cash</th><th>Unpaid bills</th><th>Satisfaction</th><th>Efficiency</th></tr></thead>
      <tbody>{snapshot.companies.map(c=><tr key={c.id}>{admin&&<td>{c.name??"Team "+c.slot}</td>}<td>{formatMoney(c.revenue)}</td><td>{formatMoney(c.expenses)}</td><td>{formatMoney(c.profit)}</td><td>{formatMoney(c.cash)}</td><td>{formatMoney(c.arrears)}</td><td>{c.satisfaction}%</td><td>{(c.efficiency/100).toFixed(1)}%</td></tr>)}</tbody></table></div>
      {!admin&&<>
        <h3>Inventory</h3>
        <div className="tt-table"><table><thead><tr><th>Product</th><th>Stock</th><th>Units sold</th><th>Pricing</th></tr></thead><tbody>{snapshot.inventory?.map(i=><tr key={i.product}><td>{productNames[i.product]??i.product}</td><td>{i.quantity}</td><td>{i.sold}</td><td>{i.pricing}</td></tr>)}</tbody></table></div>
        <h3>Production lines</h3>
        {snapshot.lines?.map(l=><div className="tt-check" key={l.line}><span>Line {l.line} · {l.product?productNames[l.product]??l.product:"Unassigned"}</span><strong>{l.due!==null? "Manufacturing "+l.quantity : l.enabled?"Ready":"Inactive"}</strong></div>)}
      </>}
    </>}
  </section>;
}
