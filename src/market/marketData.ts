import type { SupabaseClient } from "@supabase/supabase-js";
import type { MarketEvent } from "../engine/model";

// Validate the actual payload before making the team decision UI available.
export function isMarketEvent(value:unknown):value is MarketEvent{
  if(!value||typeof value!=="object")return false;
  const e=value as Partial<MarketEvent>;
  return typeof e.id==="string"&&typeof e.title==="string"&&typeof e.description==="string"
    &&typeof e.start==="number"&&Number.isFinite(e.start)&&typeof e.deadline==="number"&&Number.isFinite(e.deadline)
    &&e.deadline-e.start===60&&Array.isArray(e.options)&&e.options.length===3
    &&e.options.every(o=>!!o&&[1,2,3].includes(o.choice)&&typeof o.label==="string"&&typeof o.description==="string")
    &&new Set(e.options.map(o=>o.choice)).size===3
    &&(e.submittedChoice===null||e.submittedChoice===1||e.submittedChoice===2||e.submittedChoice===3);
}

// Exceptional recovery only: if the normal RPC reports market_event but omits
// the announcement, use existing RLS-protected reads scoped to this session/own company.
export async function recoverMarketEvent(client:SupabaseClient,sid:string,cid:string,signal:AbortSignal):Promise<MarketEvent|null>{
  const r=await client.from("tt_market_events").select("id,title,description,start_second,deadline_second")
    .eq("session_id",sid).eq("status","open").abortSignal(signal).maybeSingle();
  if(r.error||!r.data)return null;
  const e=r.data;
  const [opts,decision]=await Promise.all([
    client.from("tt_market_options").select("choice_no,label,description").eq("session_id",sid).eq("event_id",e.id).order("choice_no").abortSignal(signal),
    client.from("tt_market_decisions").select("choice_no").eq("session_id",sid).eq("event_id",e.id).eq("company_id",cid).abortSignal(signal).maybeSingle()
  ]);
  if(opts.error||decision.error||!opts.data)return null;
  const event={id:e.id,title:e.title,description:e.description,start:e.start_second,deadline:e.deadline_second,
    options:opts.data.map(o=>({choice:o.choice_no,label:o.label,description:o.description})),submittedChoice:decision.data?.choice_no??null};
  return isMarketEvent(event)?event:null;
}
