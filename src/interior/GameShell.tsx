import { useEffect,useMemo,useRef,useState } from "react";
import type { ReactNode } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Profile } from "../auth/model";
import { formatMoney } from "../auth/model";
import type { EngineCompany,EngineSnapshot } from "../engine/model";
import { lagTicks,simulatedMonth,gameDuration } from "../engine/model";
import { CityPanel } from "../city/CityPanel";
import { BusinessPanel } from "../business/BusinessPanel";
import { InteriorScene } from "./InteriorScene";
import { interiorData } from "./model";
import type { ActionSection } from "./model";
import "./game.css";
import { MarketDecision, MarketReceipt, MarketUnavailable, MarketIdle } from "../market/MarketPanel";
import { SyncClock } from "../engine/SyncClock";
import { isMarketEvent } from "../market/marketData";

type Props={client:SupabaseClient;profile:Profile;snapshot:EngineSnapshot;company:EngineCompany;failed:boolean;refreshing:boolean;onRefresh:()=>void;accountControls?:ReactNode};
const navItems:{id:ActionSection;label:string;symbol:string}[]=[
  {id:"production",label:"Production",symbol:"⚙"},{id:"sales",label:"Sales",symbol:"▥"},
  {id:"workstations",label:"Operations",symbol:"▦"},{id:"workforce",label:"Workforce",symbol:"♟"},{id:"finance",label:"Finance",symbol:"₹"}
];
export function GameShell({client,profile,snapshot,company,failed,refreshing,onRefresh,accountControls}:Props){
  const [view,setView]=useState<"interior"|"city">("interior");
  const [section,setSection]=useState<ActionSection|null>(null);
  const [motion,setMotion]=useState(()=>!window.matchMedia("(prefers-reduced-motion: reduce)").matches);
  const nav=useRef<HTMLElement>(null);
  const advisorButton=useRef<HTMLButtonElement>(null);
  const shell=useRef<HTMLElement>(null);
  const [fullscreen,setFullscreen]=useState(false);
  const [marketIdle,setMarketIdle]=useState(false);
  const [receiptView,setReceiptView]=useState(0);
  const [fullscreenError,setFullscreenError]=useState("");
  useEffect(()=>{
    const changed=()=>setFullscreen(document.fullscreenElement===shell.current);
    document.addEventListener("fullscreenchange",changed);
    return()=>document.removeEventListener("fullscreenchange",changed);
  },[]);
  async function toggleFullscreen(){
    setFullscreenError("");
    try{
      if(document.fullscreenElement===shell.current)await document.exitFullscreen();
      else if(shell.current?.requestFullscreen&&document.fullscreenEnabled)await shell.current.requestFullscreen();
      else setFullscreenError("Browser fullscreen is not available. Use your browser's fullscreen command.");
    }catch{setFullscreenError("Could not enter fullscreen. The game still fills the browser window.");}
  }
  const closeFrom=useRef<ActionSection|null>(null);
  const seenOffer=useRef<string|null>(null);
  const data=useMemo(()=>interiorData(company,snapshot),[company,snapshot]);
  const stale=failed||refreshing;
  const lag=lagTicks(snapshot.elapsed,snapshot.processedTick,gameDuration(snapshot));
  const blocked=stale||lag>20;
  const event=isMarketEvent(snapshot.marketEvent)?snapshot.marketEvent:null;
  // A missing announcement must not silently leave manual controls looking available.
  const marketOpen=!!event||snapshot.status==="market_event";
  useEffect(()=>{if(marketOpen){setSection(null);setMarketIdle(false);}else if(snapshot.marketResult)setMarketIdle(false);},[marketOpen,snapshot.marketResult?.id]);
  const animate=motion&&!stale&&(snapshot.status==="running"||snapshot.status==="market_event");
  const level=snapshot.levels?.find(l=>l.level===company.level);
  const staff=data.staff.production+data.staff.operations+data.staff.sales;
  const offerAvailable=!!snapshot.advisorOffer&&snapshot.advisorOffer.expires>snapshot.elapsed;
  const status=snapshot.status.replaceAll("_"," ");
  // A new authoritative offer opens once, without interrupting another business panel.
  // Dismissal is not a decline. The shortcut remains highlighted until server expiry/decision.
  const offerKey=offerAvailable&&snapshot.advisorOffer?profile.competition.id+":"+snapshot.advisorOffer.id:null;
  useEffect(()=>{
    if(!offerKey||blocked||snapshot.status!=="running"||seenOffer.current===offerKey)return;
    if(section==="advisor"){seenOffer.current=offerKey;return;}
    if(section!==null)return;
    seenOffer.current=offerKey;
    closeFrom.current="advisor";
    setSection("advisor");
  },[offerKey,blocked,snapshot.status,section]);
  useEffect(()=>{
    const mq=window.matchMedia("(prefers-reduced-motion: reduce)");
    const change=(e:MediaQueryListEvent)=>{if(e.matches)setMotion(false);};
    mq.addEventListener("change",change);return()=>mq.removeEventListener("change",change);
  },[]);
  function open(next:ActionSection){
    if(marketOpen)return;
    closeFrom.current=next;if(next!=="advisor")setView("interior");setSection(next);
  }
  function close(){
    setSection(null);
    const button=nav.current?.querySelector<HTMLButtonElement>("button[data-panel='"+closeFrom.current+"']");
    if(closeFrom.current==="advisor")advisorButton.current?.focus();else button?.focus();
  }
  function switchView(){
    if(marketOpen)return;
    setSection(null);setView(v=>v==="city"?"interior":"city");
  }
  return <section ref={shell} className="game-shell" data-motion={motion?"true":"false"} aria-label="Tech Tycoon company game">
    <header className="game-hud">
      <div className="game-identity">
        <div className="game-hq-mark" aria-hidden="true">TT</div>
        <div className="game-name"><h1>{company.name??"Your company"}</h1><span>L{company.level} · {level?.name??"Company"}</span></div>
        <div className={"game-state"+(stale?" game-state-warning":"")} role="status"><i/>{failed?"Connection lost":refreshing?"Refreshing":status}</div>
      </div>
      <div className="game-metrics">
        <div className="game-metric game-cash"><span>Available cash</span><strong>{formatMoney(company.cash)}</strong></div>
        <div className="game-metric"><span>Profit</span><strong className={company.profit<0?"game-negative":undefined}>{formatMoney(company.profit)}</strong></div>
        <div className="game-metric"><span>Time left</span><strong><SyncClock snapshot={snapshot} stale={stale}/></strong></div>
        <div className="game-metric"><span>Month / tick</span><strong>{simulatedMonth(snapshot.processedTick,gameDuration(snapshot))} / {gameDuration(snapshot)/300} <small>· {snapshot.processedTick}/{gameDuration(snapshot)/30}</small></strong></div>
      </div>
      <div className="game-hud-actions">
        <button className="game-mini" type="button" onClick={onRefresh} aria-label="Refresh engine snapshot" title="Refresh engine" disabled={refreshing&&!failed}>↻ <span>Refresh</span></button>
        <button className="game-mini" type="button" onClick={()=>void toggleFullscreen()} aria-pressed={fullscreen} aria-label={fullscreen?"Exit fullscreen":"Enter fullscreen"} title={fullscreen?"Exit fullscreen":"Enter fullscreen"}>{fullscreen?"↙":"⛶"} <span>{fullscreen?"Exit full screen":"Full screen"}</span></button>
        {accountControls}
      </div>
    </header>
    <div className="game-workspace">
      <div className="game-world" inert={marketOpen}>
        {view==="city"?<CityPanel company={company} snapshot={snapshot} stale={stale} onEnter={()=>setView("interior")} embedded/>:
          <InteriorScene data={data} animate={animate} offerAvailable={offerAvailable} onOpen={open}/>}
      </div>
    <div className="game-world-top" inert={marketOpen}>
      <span className="game-location">{view==="city"?"Technology district":"Company interior"}</span>
      <div className="game-world-tools">
      <button type="button" className="game-mini market-shortcut" title="Market situations — Module 12" aria-label={snapshot.marketResult?"Market: review last result":"Market situations"} onClick={()=>{if(snapshot.marketResult)setReceiptView(v=>v+1);else setMarketIdle(v=>!v);}}>⚑ Market</button>
      <button ref={advisorButton} type="button" data-panel="advisor" className={"game-mini advisor-shortcut"+(offerAvailable?" advisor-new":"")}
        disabled={marketOpen} aria-pressed={section==="advisor"} onClick={()=>section==="advisor"?close():open("advisor")}>
        <span aria-hidden="true">✦</span> {offerAvailable?"New advisor offer":"Advisor"}
      </button>
      {view==="interior"&&<button type="button" className="game-mini" aria-pressed={motion} onClick={()=>setMotion(v=>!v)}>{motion?"Pause motion":"Animate"}</button>}
      </div>
    </div>
    {(failed||lag>1)&&<div role="status" className="game-warning">{failed?"Server connection unavailable. Showing last confirmed snapshot.":"Delayed simulation ticks; server is catching up."}</div>}
    {fullscreenError&&<div className="game-fullscreen-notice" role="status">{fullscreenError}<button type="button" className="game-mini" onClick={()=>setFullscreenError("")}>Dismiss</button></div>}
    <div style={{display:"contents"}} inert={marketOpen}><BusinessPanel client={client} profile={profile} snapshot={snapshot} blocked={blocked||marketOpen} onRefresh={onRefresh} section={section} onClose={close}/></div>
    {event?<MarketDecision key={event.id} client={client} profile={profile} snapshot={snapshot} event={event} company={company} failed={stale} onRefresh={onRefresh}/>:
      marketOpen?<MarketUnavailable onRefresh={onRefresh} failed={failed}/>:
      snapshot.marketResult?<MarketReceipt key={snapshot.marketResult.id+":"+receiptView} result={snapshot.marketResult}/>:
      marketIdle?<MarketIdle onClose={()=>setMarketIdle(false)}/>:null}
    </div>
    <footer className="game-bottom">
      <div className="game-indicators">
        <span>Employees <b>{staff}/{data.employeeLimit}</b></span>
        <span>Stock <b>{data.committed}/{data.capacity}</b></span>
        <span>Satisfaction <b>{company.satisfaction}%</b></span>
        <span>Efficiency <b>{(company.efficiency/100).toFixed(1)}%</b></span>
        {data.pendingExpansion!==null&&<span>Expanding to <b>L{data.pendingExpansion}</b></span>}
      </div>
      <nav ref={nav} className="game-nav" aria-label="Company game actions">
        {navItems.map(item=><button type="button" key={item.id} data-panel={item.id} disabled={marketOpen} aria-pressed={section===item.id} onClick={()=>section===item.id?close():open(item.id)}>
          <span className="game-nav-icon" aria-hidden="true">{item.symbol}</span><span>{item.label}</span></button>)}
        <button type="button" className="game-switch" disabled={marketOpen} aria-pressed={view==="city"} onClick={switchView}>
          <span className="game-nav-icon" aria-hidden="true">{view==="city"?"⌂":"▧"}</span><span>{view==="city"?"Enter HQ":"City map"}</span></button>
      </nav>
    </footer>
  </section>;
}
