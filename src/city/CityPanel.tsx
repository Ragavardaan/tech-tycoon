import { useEffect,useRef,useState } from "react";
import type { KeyboardEvent,PointerEvent } from "react";
import { formatMoney } from "../auth/model";
import type { EngineCompany,EngineSnapshot } from "../engine/model";
import { DEFAULT_CAMERA,LEVEL_LABELS,clampCamera,focusCamera,hitsHeadquarters,levelOf,world,zoomAt } from "./model";
import type { Camera,Point } from "./model";
import { drawCity } from "./draw";
import "./city.css";

type Props={company:EngineCompany;snapshot:EngineSnapshot;stale:boolean;onEnter:()=>void;embedded?:boolean};
export function CityPanel({company,snapshot,stale,onEnter,embedded=false}:Props){
  const canvas=useRef<HTMLCanvasElement>(null);
  const host=useRef<HTMLDivElement>(null);
  const size=useRef({w:0,h:0,dpr:1});
  const camera=useRef<Camera>({...DEFAULT_CAMERA});
  const draw=useRef<()=>void>(()=>{});
  const elapsed=useRef(0);
  const drag=useRef<{id:number;start:Point;camera:Camera;moved:boolean}|null>(null);
  const [available,setAvailable]=useState(true);
  const [zoom,setZoom]=useState(100);
  const initialized=useRef(false);
  const [dragging,setDragging]=useState(false);
  const [motion,setMotion]=useState(()=>!window.matchMedia("(prefers-reduced-motion: reduce)").matches);
  const level=levelOf(company.level);
  const animate=motion&&!stale&&(snapshot.status==="waiting"||snapshot.status==="running");
  const upgrade=snapshot.upgrades?.find(u=>u.kind==="company");
  const latest=useRef({level,animate});
  useEffect(()=>{
    latest.current={level,animate};draw.current();
  },[level,animate]);

  useEffect(()=>{
    const element=canvas.current,container=host.current;
    if(!element||!container)return;
    let g:CanvasRenderingContext2D|null;
    try {g=element.getContext("2d",{alpha:false});}catch{g=null;}
    if(!g){setAvailable(false);return;}
    const context=g;
    let disposed=false,broken=false;
    function render(){
      if(disposed||broken||document.hidden||size.current.w<=0||size.current.h<=0)return;
      try{
        const {w,h,dpr}=size.current;
        drawCity(context,w,h,dpr,camera.current,latest.current.level,elapsed.current);
      }catch{
        broken=true;setAvailable(false);
      }
    }
    draw.current=render;
    function resize(){
      if(!element||!container||disposed)return;
      const rect=container.getBoundingClientRect();
      const w=Math.round(rect.width),h=Math.round(rect.height);
      if(w<=0||h<=0)return;
      const dpr=Math.min(window.devicePixelRatio||1,1.5);
      size.current={w,h,dpr};
      if(!initialized.current){
        initialized.current=true;
        if(embedded&&w>=850){camera.current={...DEFAULT_CAMERA,zoom:1.3};setZoom(130);}
      }
      element.width=Math.round(w*dpr);element.height=Math.round(h*dpr);
      camera.current=clampCamera(camera.current,w,h);
      render();
    }
    const observer=typeof ResizeObserver==="undefined"?null:new ResizeObserver(resize);
    observer?.observe(container);
    window.addEventListener("resize",resize);
    resize();
    return ()=>{
      disposed=true;observer?.disconnect();window.removeEventListener("resize",resize);
      draw.current=()=>{};
    };
  },[]);
  useEffect(()=>{
    if(!available)return;
    let last=performance.now();
    const frame=()=>{
      const now=performance.now(),dt=Math.min(.15,(now-last)/1000);
      last=now;
      if(document.hidden||!animate)return;
      elapsed.current+=dt;draw.current();
    };
    // Decorative animation only, capped at 12 FPS. There is no network access here.
    const timer=animate?window.setInterval(frame,1000/12):undefined;
    const visibility=()=>{last=performance.now();if(!document.hidden)draw.current();};
    document.addEventListener("visibilitychange",visibility);
    draw.current();
    return ()=>{if(timer!==undefined)window.clearInterval(timer);document.removeEventListener("visibilitychange",visibility);};
  },[animate,available]);
  useEffect(()=>{
    const query=window.matchMedia("(prefers-reduced-motion: reduce)");
    function changed(e:MediaQueryListEvent){if(e.matches)setMotion(false);}
    query.addEventListener("change",changed);
    return ()=>query.removeEventListener("change",changed);
  },[]);
  function apply(next:Camera){
    const {w,h}=size.current;if(!w||!h)return;
    camera.current=clampCamera(next,w,h);setZoom(Math.round(camera.current.zoom*100));draw.current();
  }
  function changeZoom(factor:number,point?:Point){
    const {w,h}=size.current;if(!w||!h)return;
    const current=camera.current;
    apply(zoomAt(current,current.zoom*factor,point??{x:w/2,y:h/2},w,h));
  }
  function recenter(){const {w,h}=size.current;apply(focusCamera(w,h,level));}
  function relative(e:PointerEvent<HTMLCanvasElement>):Point{
    const r=e.currentTarget.getBoundingClientRect();return {x:e.clientX-r.left,y:e.clientY-r.top};
  }
  function start(e:PointerEvent<HTMLCanvasElement>){
    if(e.button!==0||drag.current)return;
    e.currentTarget.focus({preventScroll:true});e.currentTarget.setPointerCapture(e.pointerId);
    drag.current={id:e.pointerId,start:relative(e),camera:{...camera.current},moved:false};
  }
  function move(e:PointerEvent<HTMLCanvasElement>){
    const d=drag.current;if(!d||d.id!==e.pointerId)return;
    const p=relative(e),dx=p.x-d.start.x,dy=p.y-d.start.y;
    if(Math.hypot(dx,dy)>5){d.moved=true;setDragging(true);}
    if(d.moved)apply({...d.camera,x:d.camera.x+dx,y:d.camera.y+dy});
  }
  function finish(e:PointerEvent<HTMLCanvasElement>,cancel=false){
    const d=drag.current;if(!d||d.id!==e.pointerId)return;
    drag.current=null;setDragging(false);
    if(e.currentTarget.hasPointerCapture(e.pointerId))e.currentTarget.releasePointerCapture(e.pointerId);
    const {w,h}=size.current;
    const p=relative(e);
    if(!cancel&&!d.moved&&Math.hypot(p.x-d.start.x,p.y-d.start.y)<=5&&hitsHeadquarters(world(p,camera.current,w,h),level))onEnter();
  }
  function keys(e:KeyboardEvent<HTMLCanvasElement>){
    const step=45,c=camera.current;
    switch(e.key){
      case "ArrowLeft":apply({...c,x:c.x+step});break;
      case "ArrowRight":apply({...c,x:c.x-step});break;
      case "ArrowUp":apply({...c,y:c.y+step});break;
      case "ArrowDown":apply({...c,y:c.y-step});break;
      case "+":case "=":changeZoom(1.2);break;
      case "-":changeZoom(1/1.2);break;
      case "Home":apply({...DEFAULT_CAMERA});break;
      case "Enter":onEnter();break;
      default:return;
    }
    e.preventDefault();
  }
  return <section className={embedded?"city-panel city-embedded":"city-panel"} aria-label="Tech Tycoon city">
    {!embedded&&<div className="city-heading">
      <div><h2>Technology district</h2><p>Explore the city or enter your headquarters.</p></div>
      <span className="city-chip">Level {level} · {LEVEL_LABELS[level]}</span>
    </div>}
    <div className="city-stage" ref={host} hidden={!available}>
      <canvas ref={canvas} className={dragging?"city-canvas city-dragging":"city-canvas"} tabIndex={0}
        aria-label="Isometric city. Arrow keys pan, plus and minus zoom, Home fits the city, Enter opens your company."
        onPointerDown={start} onPointerMove={move} onPointerUp={finishEvent=>finish(finishEvent)}
        onPointerCancel={event=>finish(event,true)} onLostPointerCapture={event=>{if(drag.current?.id===event.pointerId){drag.current=null;setDragging(false);}}}
        onKeyDown={keys}/>
      <div className="city-map-key"><i/> Your headquarters</div>
      <div className="city-map-tools" aria-label="City view controls">
        <button type="button" title="Zoom in" aria-label="Zoom in" disabled={zoom>=300} onClick={()=>changeZoom(1.25)}>+</button>
        <span>{zoom}%</span>
        <button type="button" title="Zoom out" aria-label="Zoom out" disabled={zoom<=80} onClick={()=>changeZoom(.8)}>−</button>
        <button type="button" onClick={()=>apply({...DEFAULT_CAMERA})}>Fit city</button>
        <button type="button" onClick={recenter}>Find HQ</button>
        {embedded&&<button type="button" aria-pressed={motion} onClick={()=>setMotion(v=>!v)}>{motion?"Pause traffic":"Animate"}</button>}
      </div>
    </div>
    {!available&&<p role="status" className="city-fallback">City graphics are unavailable on this browser. Your company and business controls still work.</p>}
    {!embedded&&<div className="city-card">
      <div className="city-hq-icon" aria-hidden="true"><span/><span/><span/></div>
      <div className="city-company"><span>Your headquarters</span><h3>{company.name??"Unnamed company"}</h3>
        <p>{formatMoney(company.cash)} cash · {LEVEL_LABELS[level]}{stale?" · last known snapshot":""}</p>
        {upgrade&&<p>Expansion to level {upgrade.toLevel} in progress · {Math.max(0,upgrade.due-snapshot.elapsed)}s remaining (server snapshot)</p>}
      </div>
      <button className="tt-primary city-enter" type="button" onClick={onEnter}>Enter company <span aria-hidden="true">→</span></button>
    </div>}
    {available&&!embedded&&<div className="city-foot"><span>Drag to explore · click your headquarters to enter. Other buildings are fictional scenery.</span>
      <button type="button" aria-pressed={motion} className="tt-secondary" onClick={()=>setMotion(v=>!v)}>{motion?"Pause traffic":"Animate traffic"}</button></div>}
  </section>;
}
