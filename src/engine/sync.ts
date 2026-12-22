import type { EngineSnapshot } from "./model";
import { gameDuration } from "./model";
export type SyncReply={revision:string;elapsed:number;status:EngineSnapshot["status"];processedTick:number;snapshot:EngineSnapshot|null};
export const FULL_REFRESH_MS=60000;
const statuses=["waiting","running","paused","market_event","finished","results_published"];
export function mergeSync(reply:unknown,previous:EngineSnapshot|null,revision:string|null,receivedAt:number):{snapshot:EngineSnapshot;revision:string;full:boolean}{
  if(!reply||typeof reply!=="object")throw new Error("Missing sync response");
  const r=reply as SyncReply;
  const duration=gameDuration(r.snapshot??previous??{});
  if(!Number.isInteger(duration)||duration<900||duration>7200||duration%300!==0||typeof r.revision!=="string"||!r.revision||!Number.isInteger(r.elapsed)||r.elapsed<0||r.elapsed>duration||
    !Number.isInteger(r.processedTick)||r.processedTick<0||r.processedTick>duration/30||!statuses.includes(r.status))throw new Error("Invalid sync response");
  const full=r.snapshot!==null&&r.snapshot!==undefined;
  const base=full?r.snapshot:previous;
  if(!base||!Array.isArray(base.companies)||(!full&&r.revision!==revision)||
    base.status!==r.status||base.processedTick!==r.processedTick)throw new Error("Full snapshot required");
  return {snapshot:{...base,status:r.status,processedTick:r.processedTick,elapsed:r.elapsed,receivedAt},revision:r.revision,full};
}
export function pollDelay(status:EngineSnapshot["status"]|undefined,hidden:boolean,failures:number,jitter=0){
  const active=status==="running"||status==="market_event";
  const base=failures?Math.min(20000,2000*2**Math.min(failures-1,4)):hidden?12000:active?4000:8000;
  return base+Math.max(0,Math.min(500,Math.floor(jitter)));
}
export function displayElapsed(snapshot:Pick<EngineSnapshot,"elapsed"|"status"|"receivedAt"|"durationSeconds">,now:number,stale=false){
  if(stale||snapshot.receivedAt===undefined||!["running","market_event"].includes(snapshot.status))return snapshot.elapsed;
  return Math.min(gameDuration(snapshot),snapshot.elapsed+Math.floor(Math.min(8000,Math.max(0,now-snapshot.receivedAt))/1000));
}
