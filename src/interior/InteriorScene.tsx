import { useEffect,useRef,useState } from "react";
import type { MouseEvent } from "react";
import { floorAt,ROOM_INFO,roomAt } from "./model";
import type { ActionSection,InteriorData } from "./model";
import { renderInterior } from "./draw";
import "./InteriorScene.css";

type Props={data:InteriorData;animate:boolean;offerAvailable:boolean;onOpen:(section:ActionSection)=>void};
export function InteriorScene({data,animate,offerAvailable,onOpen}:Props){
  const host=useRef<HTMLDivElement>(null),canvas=useRef<HTMLCanvasElement>(null);
  const size=useRef({w:0,h:0,dpr:1}),animation=useRef(0);
  const latest=useRef({data,animate});
  const render=useRef<()=>void>(()=>{});
  const [available,setAvailable]=useState(true);
  useEffect(()=>{latest.current={data,animate};render.current();},[data,animate]);
  useEffect(()=>{
    const node=canvas.current,container=host.current;
    if(!node||!container)return;
    let ctx:CanvasRenderingContext2D|null;
    try{ctx=node.getContext("2d",{alpha:true});}catch{ctx=null;}
    if(!ctx){setAvailable(false);return;}
    const g=ctx;let disposed=false,broken=false;
    function paint(){
      if(disposed||broken||document.hidden)return;
      const {w,h,dpr}=size.current;if(!w||!h)return;
      try{renderInterior(g,w,h,dpr,latest.current.data,animation.current,latest.current.animate);}
      catch{broken=true;setAvailable(false);}
    }
    render.current=paint;
    function resize(){
      if(disposed||!node||!container)return;
      const w=Math.round(container.clientWidth),h=Math.round(container.clientHeight);
      if(!w||!h)return;
      const dpr=Math.min(1.5,window.devicePixelRatio||1);
      size.current={w,h,dpr};
      node.width=Math.round(w*dpr);node.height=Math.round(h*dpr);
      paint();
    }
    const observer=typeof ResizeObserver!=="undefined"?new ResizeObserver(resize):null;
    observer?.observe(container);window.addEventListener("resize",resize);resize();
    return()=>{disposed=true;observer?.disconnect();window.removeEventListener("resize",resize);render.current=()=>{};};
  },[]);
  useEffect(()=>{
    if(!available)return;
    let last=performance.now();
    function update(){
      const now=performance.now(),dt=Math.min(.15,(now-last)/1000);last=now;
      if(document.hidden||!animate)return;
      animation.current+=dt;render.current();
    }
    const timer=animate?window.setInterval(update,1000/12):undefined;
    const visible=()=>{last=performance.now();if(!document.hidden)render.current();};
    document.addEventListener("visibilitychange",visible);render.current();
    return()=>{if(timer!==undefined)window.clearInterval(timer);document.removeEventListener("visibilitychange",visible);};
  },[animate,available]);
  function clickFloor(e:MouseEvent<HTMLCanvasElement>){
    const r=e.currentTarget.getBoundingClientRect();
    const {w,h}=size.current;
    if(!w||!h)return;
    const section=roomAt(floorAt({x:(e.clientX-r.left)*w/r.width,y:(e.clientY-r.top)*h/r.height},w,h));
    if(section)onOpen(section);
  }
  function renderRoom(room:typeof ROOM_INFO[number]){
    const detail=room.id==="warehouse"?data.committed+" / "+data.capacity+" spaces":room.id==="production"?data.machines.filter(m=>m.batch).length+" / "+data.machines.length+" batches · L"+data.stations.production:data.staff[room.id]+" staff · L"+data.stations[room.id];
    return <button key={room.id} type="button" className={"room-marker marker-"+room.id}
      onClick={()=>onOpen(room.section)} aria-label={room.label+" — "+detail+". Open management."}>
      <span className="room-dot"/><span className="room-marker-copy"><strong>{room.label}</strong><small>{detail}</small></span><span className="room-arrow" aria-hidden="true">›</span>
    </button>;
  }
  return <div className="interior-scene interior-with-docks" aria-label="Company interior">
    <div ref={host} className="interior-render-area">
      <canvas ref={canvas} className="interior-canvas" hidden={!available} onClick={clickFloor} aria-label="Isometric company floor: sales, operations, production and warehouse. Use the labelled department buttons to manage your company."/>
      {!available&&<div className="interior-fallback" role="status">Interior graphics are unavailable. Use the department buttons; all business actions remain available.</div>}
    </div>
    <div className="interior-room-dock dock-left" aria-label="Office departments" role="group">
      {ROOM_INFO.filter(room=>room.id==="sales"||room.id==="operations").map(renderRoom)}
      <button type="button" className={"room-marker marker-advisor"+(offerAvailable?" advisor-new":"")}
        onClick={()=>onOpen("advisor")} aria-label={offerAvailable?"Business advisor, new opportunity":"Open business advisor"}>
        <span className="room-dot"/><span className="room-marker-copy"><strong>Advisor</strong><small>{offerAvailable?"New opportunity":"Business advice"}</small></span><span className="room-arrow" aria-hidden="true">›</span>
      </button>
    </div>
    <div className="interior-room-dock dock-right" aria-label="Factory departments" role="group">
      {ROOM_INFO.filter(room=>room.id==="production"||room.id==="warehouse").map(renderRoom)}
    </div>
  </div>;
}
