import { useEffect,useState } from "react";
import type { EngineSnapshot } from "./model";
import { remainingTime,gameDuration } from "./model";
import { displayElapsed } from "./sync";
export function useDisplayElapsed(snapshot:EngineSnapshot,stale:boolean){
  const [,setElapsed]=useState(()=>displayElapsed(snapshot,performance.now(),stale));
  useEffect(()=>{
    const update=()=>setElapsed(displayElapsed(snapshot,performance.now(),stale));
    update();
    if(stale||!["running","market_event"].includes(snapshot.status))return;
    const timer=window.setInterval(()=>{if(!document.hidden)update();},250);
    document.addEventListener("visibilitychange",update);
    return()=>{window.clearInterval(timer);document.removeEventListener("visibilitychange",update);};
  },[snapshot,stale]);
  return displayElapsed(snapshot,performance.now(),stale);
}
export function SyncClock({snapshot,stale}:{snapshot:EngineSnapshot;stale:boolean}){
  const elapsed=useDisplayElapsed(snapshot,stale);
  return <>{snapshot.status==="finished"||snapshot.status==="results_published"?"00:00":remainingTime(elapsed,gameDuration(snapshot))}</>;
}
export function MarketSeconds({snapshot,deadline,stale}:{snapshot:EngineSnapshot;deadline:number;stale:boolean}){
  return <>{Math.max(0,deadline-useDisplayElapsed(snapshot,stale))}</>;
}
