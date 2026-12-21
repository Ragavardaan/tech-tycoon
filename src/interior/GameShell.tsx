import { useEffect,useMemo,useRef,useState } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Profile } from "../auth/model";
import { formatMoney } from "../auth/model";
import type { EngineCompany,EngineSnapshot } from "../engine/model";
import { lagTicks,remainingTime,simulatedMonth } from "../engine/model";
import { CityPanel } from "../city/CityPanel";
import { BusinessPanel } from "../business/BusinessPanel";
import { InteriorScene } from "./InteriorScene";
import { interiorData } from "./model";
import type { ActionSection } from "./model";
import "./game.css";

type Props={client:SupabaseClient;profile:Profile;snapshot:EngineSnapshot;company:EngineCompany;failed:boolean;refreshing:boolean;onRefresh:()=>void};
const navItems:{id:ActionSection;label:string;symbol:string}[]=[
  {id:"production",label:"Production",symbol:"⚙"},{id:"sales",label:"Sales",symbol:"▥"},
  {id:"workstations",label:"Operations",symbol:"▦"},{id:"workforce",label:"Workforce",symbol:"♟"},{id:"finance",label:"Finance",symbol:"₹"}
];
export function GameShell({client,profile,snapshot,company,failed,refreshing,onRefresh}:Props){
  const [view,setView]=useState<"interior"|"city">("interior");
  const [section,setSection]=useState<ActionSection|null>(null);
  const [motion,setMotion]=useState(()=>!window.matchMedia("(prefers-reduced-motion: reduce)").matches);
  const nav=useRef<HTMLElement>(null);
  const closeFrom=useRef<ActionSection|null>(null);
  const data=useMemo(()=>interiorData(company,snapshot),[company,snapshot]);
  const stale=failed||refreshing;
  const lag=lagTicks(snapshot.elapsed,snapshot.processedTick);
  const blocked=stale||lag>20;
  const animate=motion&&!stale&&snapshot.status==="running";
  const level=snapshot.levels?.find(l=>l.level===company.level);
  const staff=data.staff.production+data.staff.operations+data.staff.sales;
  const status=snapshot.status.replaceAll("_"," ");
  useEffect(()=>{
    const mq=window.matchMedia("(prefers-reduced-motion: reduce)");
    const change=(e:MediaQueryListEvent)=>{if(e.matches)setMotion(false);};
    mq.addEventListener("change",change);return()=>mq.removeEventListener("change",change);
  },[]);
  function open(next:ActionSection){
    closeFrom.current=next;setView("interior");setSection(next);
  }
  function close(){
    setSection(null);
    const button=nav.current?.querySelector<HTMLButtonElement>("button[data-panel='"+closeFrom.current+"']");
    button?.focus();
  }
  function switchView(){
    setSection(null);setView(v=>v==="city"?"interior":"city");
  }
  return <section className="game-shell" aria-label="Tech Tycoon company game">
    <div className="game-world">
      {view==="city"?<CityPanel company={company} snapshot={snapshot} stale={stale} onEnter={()=>setView("interior")} embedded/>:
        <InteriorScene data={data} animate={animate} onOpen={open}/>}
    </div>
    <header className="game-hud">
      <div className="game-identity">
        <div className="game-hq-mark" aria-hidden="true">TT</div>
        <div className="game-name"><h1>{company.name??"Your company"}</h1><span>L{company.level} · {level?.name??"Company"}</span></div>
        <div className={"game-state"+(stale?" game-state-warning":"")} role="status"><i/>{failed?"Connection lost":refreshing?"Refreshing":status}</div>
        <button className="game-mini" type="button" onClick={onRefresh} aria-label="Refresh engine snapshot" disabled={refreshing&&!failed}>↻ <span>Refresh</span></button>
      </div>
      <div className="game-metrics">
        <div className="game-metric game-cash"><span>Available cash</span><strong>{formatMoney(company.cash)}</strong></div>
        <div className="game-metric"><span>Profit</span><strong className={company.profit<0?"game-negative":undefined}>{formatMoney(company.profit)}</strong></div>
        <div className="game-metric"><span>Time left</span><strong>{remainingTime(snapshot.elapsed)}</strong></div>
        <div className="game-metric"><span>Month / tick</span><strong>{simulatedMonth(snapshot.processedTick)} / 18 <small>· {snapshot.processedTick}/180</small></strong></div>
      </div>
    </header>
    <div className="game-world-top">
      <span className="game-location">{view==="city"?"Technology district":"Company interior"}</span>
      {view==="interior"&&<button type="button" className="game-mini" aria-pressed={motion} onClick={()=>setMotion(v=>!v)}>{motion?"Pause motion":"Animate"}</button>}
    </div>
    {(failed||lag>1)&&<div role="status" className="game-warning">{failed?"Server connection unavailable. Showing last confirmed snapshot.":"Delayed simulation ticks; server is catching up."}</div>}
    <footer className="game-bottom">
      <div className="game-indicators">
        <span>Employees <b>{staff}/{data.employeeLimit}</b></span>
        <span>Stock <b>{data.committed}/{data.capacity}</b></span>
        <span>Satisfaction <b>{company.satisfaction}%</b></span>
        <span>Efficiency <b>{(company.efficiency/100).toFixed(1)}%</b></span>
        {data.pendingExpansion!==null&&<span>Expanding to <b>L{data.pendingExpansion}</b></span>}
      </div>
      <nav ref={nav} className="game-nav" aria-label="Company game actions">
        {navItems.map(item=><button type="button" key={item.id} data-panel={item.id} aria-pressed={section===item.id} onClick={()=>section===item.id?close():open(item.id)}>
          <span className="game-nav-icon" aria-hidden="true">{item.symbol}</span><span>{item.label}</span></button>)}
        <button type="button" className="game-switch" aria-pressed={view==="city"} onClick={switchView}>
          <span className="game-nav-icon" aria-hidden="true">{view==="city"?"⌂":"▧"}</span><span>{view==="city"?"Enter HQ":"City map"}</span></button>
      </nav>
    </footer>
    <BusinessPanel client={client} profile={profile} snapshot={snapshot} blocked={blocked} onRefresh={onRefresh} section={section} onClose={close}/>
  </section>;
}
