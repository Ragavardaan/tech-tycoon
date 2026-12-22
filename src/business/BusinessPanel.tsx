import { useEffect, useRef, useState } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Profile } from "../auth/model";
import { formatMoney } from "../auth/model";
import type { Department, EngineSnapshot, Line, Product } from "../engine/model";
import { useCommand } from "./useCommand";
import type { Command } from "./useCommand";
import "./business.css";
import type { ActionSection } from "../interior/model";
import { AdvisorPanel } from "./AdvisorPanel";
import { productionCapacity,staffForLines,productionStatus } from "./productionStatus";
import { AdvisorInsights } from "./AdvisorInsights";
import { ACTION_LABELS } from "../interior/model";

const departments:Department[]=["production","sales","operations"];
const cap=(s:string)=>s[0].toUpperCase()+s.slice(1);
const money=formatMoney;
const until=(due:number,elapsed:number)=>Math.max(0,due-elapsed)+"s";
function Feedback({cmd}:{cmd:Command}){
  return <div className="biz-feedback" aria-live="polite">
    {cmd.message&&<p className={cmd.error?"tt-error":"tt-good"}>{cmd.message}</p>}
    {cmd.pending&&<div><p>Unconfirmed request: {cmd.pending.action.replaceAll("_"," ")}</p><button className="tt-secondary" disabled={cmd.busy} onClick={cmd.retry}>{cmd.busy?"Sending…":"Retry same request"}</button></div>}
  </div>;
}
function LineControls({line,products,level,warehouse,elapsed,costs,seconds,busy,pending,cmd,cash,arrears,waitingReason}:{
  line:Line;products:Product[];level:number;warehouse:number;elapsed:number;costs:number[];seconds:number[];
  busy:boolean;pending:number|undefined;cmd:Command;cash:number;arrears:number;waitingReason:string;
}){
  const [product,setProduct]=useState(line.product??products.find(p=>p.unlockLevel<=level)?.id??"");
  const [target,setTarget]=useState(String(line.target));
  useEffect(()=>{setProduct(line.product??products.find(p=>p.unlockLevel<=level)?.id??"");setTarget(String(line.target));},[line.product,line.target,level,products.length]);
  const nextCost=costs[line.machineLevel-1];
  return <article className="biz-card">
    <div className="biz-heading"><h3>Production line {line.line}</h3><span className="biz-chip">{line.enabled?"Enabled":"Stopped"}</span></div>
    {line.due!==null?<p>In progress: {line.quantity} × {products.find(p=>p.id===line.batchProduct)?.name??line.batchProduct} · {until(line.due,elapsed)} remaining</p>:<p>{waitingReason}</p>}
    <label>Product<select value={product} disabled={busy} onChange={e=>setProduct(e.target.value)}>{products.map(p=><option key={p.id} value={p.id} disabled={p.unlockLevel>level}>{p.name}{p.unlockLevel>level?" — unlock at L"+p.unlockLevel:""}</option>)}</select></label>
    <label>Stock target<input type="number" min={1} max={warehouse} step={1} value={target} disabled={busy} onChange={e=>setTarget(e.target.value)}/></label>
    <div className="biz-buttons"><button className="tt-primary" disabled={busy||!product||!Number.isInteger(Number(target))||Number(target)<1||Number(target)>warehouse}
       onClick={()=>void cmd.send("set_line",{line:line.line,product,target:Number(target)})}>{line.enabled?"Apply settings":"Start production"}</button>
      <button className="tt-secondary" disabled={busy||!line.enabled} onClick={()=>void cmd.send("stop_line",{line:line.line})}>Stop</button></div>
    <div className="biz-divider"/>
    <p>Machine level {line.machineLevel} / 3</p>
    {pending!==undefined?<p>Upgrade completes in {until(pending,elapsed)}</p>:line.machineLevel<3?
      <button className="tt-secondary" disabled={busy||cash<nextCost||arrears>0} onClick={()=>void cmd.send("upgrade_machine",{line:line.line,level:line.machineLevel})}>Upgrade · {money(nextCost)} · {seconds[line.machineLevel-1]}s</button>:<p>Maximum level</p>}
  </article>;
}
export function BusinessPanel({client,profile,snapshot,blocked,onRefresh,section,onClose}:{client:SupabaseClient;profile:Profile;snapshot:EngineSnapshot;blocked:boolean;onRefresh:()=>void;section:ActionSection|null;onClose:()=>void}){
  const cmd=useCommand(client,profile.competition.id,profile.userId,false,onRefresh);
  const heading=useRef<HTMLHeadingElement>(null);
  const content=useRef<HTMLDivElement>(null);
  useEffect(()=>{if(section){if(content.current)content.current.scrollTop=0;heading.current?.focus({preventScroll:true});}},[section]);
  const [hireDept,setHireDept]=useState<Department>("production");
  const [from,setFrom]=useState<Department>("sales");
  const [to,setTo]=useState<Department>("production");
  const c=snapshot.companies.find(c=>c.id===profile.membership.company_id),r=snapshot.rules,products=snapshot.products,levels=snapshot.levels;
  if(!c||!r||!products||!levels||!snapshot.workforce||!snapshot.workstations||!snapshot.lines||!snapshot.upgrades||!snapshot.inventory)
    return <div className="game-action-error" role="status">Business data unavailable. Refresh engine.</div>;
  const lv=levels.find(x=>x.level===c.level);
  if(!lv)return <div className="game-action-error" role="status">Missing company level configuration.</div>;
  const next=levels.find(x=>x.level===c.level+1);
  const staff=snapshot.workforce.reduce((sum,w)=>sum+w.count,0);
  const disabled=blocked||cmd.busy||!!cmd.pending||snapshot.status!=="running"||snapshot.elapsed>=5400;
  const pendingCompany=snapshot.upgrades.find(u=>u.kind==="company");
  const productionStaff=snapshot.workforce.find(w=>w.department==="production")?.count??0;
  const lineCapacity=productionCapacity(productionStaff,lv.lines);
  const stock=snapshot.inventory.reduce((n,i)=>n+i.quantity,0);
  const reserved=snapshot.lines.reduce((n,l)=>n+(l.quantity??0),0);
  return <>
    {!section&&(cmd.message||cmd.pending)&&<div className="game-command-toast"><Feedback cmd={cmd}/></div>}
    <aside className={"game-action-drawer"+(section==="advisor"?" game-advisor-dialog":"")} hidden={!section} aria-label={section?ACTION_LABELS[section]:"Company management"}
      onKeyDown={e=>{if(e.key==="Escape"){e.stopPropagation();onClose();}}}>
    <div className="game-drawer-head"><div><span className="biz-chip">Level {c.level} · {lv.name}</span>
      <h2 tabIndex={-1} ref={heading}>{section?ACTION_LABELS[section]:"Manage company"}</h2></div>
      {section!=="advisor"&&<button type="button" className="tt-secondary" aria-label="Close management panel" onClick={onClose}>✕</button>}</div>
    <div ref={content} className="biz-panel game-drawer-content">
    {section!=="advisor"&&snapshot.status!=="running"&&<p className="biz-note">{snapshot.status==="waiting"?"Business controls unlock when the administrator starts the competition.":"Business actions are unavailable while the competition is "+snapshot.status.replaceAll("_"," ")+ "."}</p>}
    {section!=="advisor"&&blocked&&<p className="biz-note">Updating server state. Controls are temporarily disabled.</p>}
    <Feedback cmd={cmd}/>
    <section hidden={section!=="advisor"}>{section==="advisor"&&<><AdvisorInsights snapshot={snapshot} company={c} blocked={blocked}/><AdvisorPanel snapshot={snapshot} company={c} blocked={blocked} disabled={disabled} cmd={cmd} onClose={onClose}/></>}</section>
    <section hidden={section!=="production"}><div className="biz-heading"><h2>Manufacturing</h2><span>{stock+reserved} / {lv.warehouse} warehouse spaces committed</span></div>
    <p>Set a stock target and let production run automatically. Stopping or switching preserves the current batch.</p>
    <p className="biz-note">Production staffing: {productionStaff} · Supports {lineCapacity}/{lv.lines} unlocked lines concurrently. {lineCapacity<lv.lines?("Add "+Math.max(0,staffForLines(lv.lines)-productionStaff)+" production staff to run all unlocked lines."):"Full workforce capacity."}</p>
    <div className="biz-grid">{snapshot.lines.map(l=><LineControls key={l.line} line={l} products={products} level={c.level} warehouse={lv.warehouse}
      elapsed={snapshot.elapsed} costs={r.machineCosts} seconds={r.equipmentSeconds} busy={disabled} cash={c.cash} arrears={c.arrears}
      waitingReason={productionStatus(l,snapshot,c,lv)} pending={snapshot.upgrades?.find(u=>u.kind==="machine"&&u.line===l.line)?.due} cmd={cmd}/>)}</div></section>
    <section hidden={section!=="sales"}><h2>Products and pricing</h2><div className="biz-grid">{products.map(p=>{
      const i=snapshot.inventory?.find(i=>i.product===p.id);const locked=p.unlockLevel>c.level;
      return <article className="biz-card" key={p.id}><div className="biz-heading"><h3>{p.name}</h3><span className="biz-chip">{locked?"Unlock at L"+p.unlockLevel:"Available"}</span></div>
        <p>Stock: {i?.quantity??0} · Sold: {i?.sold??0}</p><p>Base cost {money(p.cost)} · Base price {money(p.price)}</p>
        <label>Selling price<select value={i?.pricing??"standard"} disabled={disabled||locked} onChange={e=>void cmd.send("set_price",{product:p.id,strategy:e.target.value})}>
          <option value="budget">Budget · {money(Math.floor(p.price*90/100))} · 130% demand</option>
          <option value="standard">Standard · {money(p.price)} · 100% demand</option>
          <option value="premium">Premium · {money(Math.floor(p.price*115/100))} · 70% demand</option>
        </select></label></article>;
    })}</div></section>
    <section hidden={section!=="workforce"}><div className="biz-heading"><h2>Workforce</h2><span>{staff} / {lv.employeeLimit} employees</span></div>
      <div className="biz-grid">{snapshot.workforce.map(w=><article className="biz-card" key={w.department}><h3>{cap(w.department)}</h3><strong className="biz-number">{w.count}</strong>
        <p>Salary {money(r.salary)} per employee / month</p></article>)}</div>
      <div className="biz-grid">
        <article className="biz-card"><h3>Hire an employee</h3><label>Department<select value={hireDept} disabled={disabled} onChange={e=>setHireDept(e.target.value as Department)}>{departments.map(d=><option key={d}>{d}</option>)}</select></label>
          <button className="tt-primary" disabled={disabled||staff>=lv.employeeLimit||c.cash<r.hireCost||c.arrears>0} onClick={()=>void cmd.send("hire",{department:hireDept,quantity:1})}>Hire · {money(r.hireCost)}</button></article>
        <article className="biz-card"><h3>Reassign one employee</h3>
          <label>From<select value={from} disabled={disabled} onChange={e=>setFrom(e.target.value as Department)}>{departments.map(d=><option key={d}>{d}</option>)}</select></label>
          <label>To<select value={to} disabled={disabled} onChange={e=>setTo(e.target.value as Department)}>{departments.map(d=><option key={d}>{d}</option>)}</select></label>
          <button className="tt-secondary" disabled={disabled||from===to||!(snapshot.workforce?.find(w=>w.department===from)?.count)} onClick={()=>void cmd.send("move_staff",{from,to,quantity:1})}>Transfer employee · Free</button></article></div>
    </section>
    <section hidden={section!=="workstations"}><h2>Department workstations</h2><div className="biz-grid">{snapshot.workstations.map(w=>{
      const p=snapshot.upgrades?.find(u=>u.kind==="workstation"&&u.department===w.department);
      return <article className="biz-card" key={w.department}><h3>{cap(w.department)} · Level {w.level}</h3>
      <p>{w.department==="production"?"Larger batches":w.department==="sales"?"Higher sales reach":"Lower overhead and better service"}</p>
      {p?<p>Upgrade completes in {until(p.due,snapshot.elapsed)}</p>:w.level<3?<button className="tt-secondary" disabled={disabled||c.cash<r.workstationCosts[w.level-1]||c.arrears>0}
        onClick={()=>void cmd.send("upgrade_workstation",{department:w.department,level:w.level})}>Upgrade · {money(r.workstationCosts[w.level-1])} · {r.equipmentSeconds[w.level-1]}s</button>:<p>Maximum level</p>}</article>;
    })}</div></section>
    <section hidden={section!=="finance"} className="biz-grid">
      <article className="biz-card game-finance-summary"><h2>Financial overview</h2>
        <dl>{[["Revenue",money(c.revenue)],["Expenses",money(c.expenses)],["Profit",money(c.profit)],["Cash",money(c.cash)],["Unpaid bills",money(c.arrears)],["Satisfaction",c.satisfaction+"%"],["Efficiency",(c.efficiency/100).toFixed(1)+"%"]].map(([label,value])=><div key={label}><dt>{label}</dt><dd>{value}</dd></div>)}</dl>
      </article>
      <article className="biz-card"><h2>Company expansion</h2><p>{lv.name} · {lv.lines} production lines · {lv.warehouse} warehouse capacity</p>
      {pendingCompany?<p>Level {pendingCompany.toLevel} completes in {until(pendingCompany.due,snapshot.elapsed)}</p>:next?<><p>Next: {next.name} · {next.lines} lines · {next.employeeLimit} employees · {next.warehouse} stock capacity</p>
      <button className="tt-primary" disabled={disabled||c.cash<next.cost||c.arrears>0} onClick={()=>void cmd.send("upgrade_company",{level:c.level})}>Expand · {money(next.cost)} · {next.duration}s</button></>:<p>Maximum company level</p>}</article>
      <article className="biz-card"><h2>Emergency loan</h2><p>One loan per company. Borrow when cash is below {money(r.loanThreshold)}; no new loan in the final five minutes.</p>
        {snapshot.loan?<><p>Outstanding: {money(snapshot.loan.outstanding)}</p>{snapshot.loan.outstanding>0?<button className="tt-secondary" disabled={disabled||c.cash<snapshot.loan.outstanding||c.arrears>0}
          onClick={()=>void cmd.send("repay")}>Repay full loan</button>:<p>Repaid — already used</p>}</>:<><p>Receive {money(r.loanAmount)} · Repay {money(r.loanRepayment)}</p>
          <button className="tt-secondary" disabled={disabled||c.cash>=r.loanThreshold||snapshot.elapsed>=5400-r.loanCutoff} onClick={()=>void cmd.send("borrow")}>Borrow emergency funds</button></>}</article></section>
  </div></aside></>;
}

export function RehearsalControl({client,profile,snapshot,blocked,onRefresh}:{client:SupabaseClient;profile:Profile;snapshot:EngineSnapshot;blocked:boolean;onRefresh:()=>void}){
  const cmd=useCommand(client,profile.competition.id,profile.userId,true,onRefresh);
  const [confirmed,setConfirmed]=useState(false);
  const count=snapshot.companies.filter(c=>c.name!==null).length;
  const disabled=blocked||cmd.busy||!!cmd.pending||!snapshot.rehearsal;
  return <div className="biz-card biz-rehearsal"><h2>Development rehearsal</h2>
    <p>{snapshot.rehearsal?"Rehearsal marked — not the official competition.":"Prepare the optional rehearsal in Supabase first. Official game start remains disabled."}</p>
    <p>Registered: {count}/15 · Scheduler: {snapshot.schedulerActive?"Active":"Inactive"} · {snapshot.status.replaceAll("_"," ")}</p>
    {snapshot.status==="waiting"&&snapshot.rehearsal&&<label className="biz-confirm"><input type="checkbox" checked={confirmed} onChange={e=>setConfirmed(e.target.checked)}/>I am starting a development rehearsal only.</label>}
    <div className="biz-buttons">
      {snapshot.status==="waiting"&&<button className="tt-primary" disabled={disabled||!confirmed||count!==15||!snapshot.schedulerActive} onClick={()=>void cmd.send("start")}>Start rehearsal</button>}
      {(snapshot.status==="running"||snapshot.status==="market_event")&&<button className="tt-secondary" disabled={disabled} onClick={()=>void cmd.send("pause")}>Pause rehearsal</button>}
      {snapshot.status==="paused"&&<button className="tt-primary" disabled={disabled||!snapshot.schedulerActive} onClick={()=>void cmd.send("resume")}>Resume rehearsal</button>}
    </div>
    <Feedback cmd={cmd}/>
  </div>;
}
