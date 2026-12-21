import { useRef, useState } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";

type Body=Record<string,string|number>;
type Request={id:string;action:string;body:Body};
function readPending(key:string):Request|null {
  try{
    const raw=sessionStorage.getItem(key);
    if(!raw)return null;
    const value=JSON.parse(raw) as Request;
    return typeof value.id==="string"&&typeof value.action==="string"&&value.body&&typeof value.body==="object"?value:null;
  }catch{return null;}
}
// Persist a pending request before sending it. Refresh/reconnect retries the identical UUID and payload.
// Storage is scoped by user, competition and command type. Never stores auth credentials.
export function useCommand(client:SupabaseClient,sessionId:string,userId:string,admin:boolean,onRefresh:()=>void){
  const key="tt-pending-v6:"+userId+":"+sessionId+":"+(admin?"admin":"team");
  const [pending,setPending]=useState<Request|null>(()=>readPending(key));
  const [busy,setBusy]=useState(false);
  const [message,setMessage]=useState("");
  const [error,setError]=useState(false);
  const inFlight=useRef(false);
  async function send(action:string,body:Body={}){
    if(inFlight.current)return;
    const existing=readPending(key)??pending;
    const req=existing??{id:crypto.randomUUID(),action,body};
    if(existing&&(action!==existing.action||JSON.stringify(body)!==JSON.stringify(existing.body)))return;
    inFlight.current=true;setBusy(true);setMessage("");setError(false);
    try{
      // Do not dispatch a mutation if it cannot be persisted for an uncertain retry.
      try{sessionStorage.setItem(key,JSON.stringify(req));}catch{
        setMessage("Browser storage unavailable. Allow session storage before changing the business.");setError(true);return;
      }
      setPending(req);
      const call=admin
        ?client.rpc("tt_engine_control",{p_session_id:sessionId,p_request_id:req.id,p_command:req.action})
        :client.rpc("tt_business_action",{p_session_id:sessionId,p_request_id:req.id,p_action:req.action,p_body:req.body});
      const controller=new AbortController();
      const timer=window.setTimeout(()=>controller.abort(),20000);
      try{
        const result=await call.abortSignal(controller.signal);
        if(result.error){
          // Known database rejection is a rolled-back transaction; an unknown/transport failure
          // can have committed, so keep the original UUID and allow only an exact retry.
          if(/^(P0001|42501|22[A-Z0-9]{3}|23[A-Z0-9]{3})$/.test(result.error.code??"")){
            sessionStorage.removeItem(key);setPending(null);
            setMessage(result.error.message);setError(true);onRefresh();
          }else{
            setMessage("Result not confirmed. Retry the same request; do not submit another action.");setError(true);
          }
        }else{
          sessionStorage.removeItem(key);setPending(null);
          setMessage("Action confirmed.");setError(false);onRefresh();
        }
      }finally{window.clearTimeout(timer);}
    }catch{
      setMessage("Connection interrupted. Retry the same request to confirm the outcome.");setError(true);
    }finally{inFlight.current=false;setBusy(false);}
  }
  function retry(){if(pending)void send(pending.action,pending.body);}
  return {pending,busy,message,error,send,retry};
}
export type Command=ReturnType<typeof useCommand>;
