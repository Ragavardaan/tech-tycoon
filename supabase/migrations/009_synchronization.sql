-- Schema 9: read-only conditional snapshots. No economy, scheduler, or permissions changes to existing RPCs.
begin;
do $$
begin
  if public.tt_schema_version()<>8 then raise exception 'Schema 8 required'; end if;
  if tt_private.rehearsal_cron_active() then raise exception 'Deactivate engine Cron first'; end if;
  if not exists(select 1 from public.tt_sessions where status='waiting' and processed_tick=0 and elapsed_at_anchor_seconds=0) then
    raise exception 'Fresh waiting competition required';
  end if;
end $$;

create function public.tt_sync_snapshot(p_session_id uuid,p_revision text default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  s public.tt_sessions%rowtype; m public.tt_memberships%rowtype;
  sec integer; versions jsonb; open_event uuid; decision integer;
  submitted integer; scheduler boolean; used_events integer;
  offers jsonb; campaigns jsonb; revision text; payload jsonb;
begin
  select * into m from public.tt_memberships where session_id=p_session_id and user_id=auth.uid();
  if not found then raise exception 'Membership required' using errcode='42501'; end if;
  select * into strict s from public.tt_sessions where id=p_session_id;
  sec:=tt_private.engine_elapsed(s,statement_timestamp());
  select coalesce(jsonb_agg(jsonb_build_array(c.id,c.state_version) order by c.slot),'[]'::jsonb)
    into versions from public.tt_companies c where c.session_id=s.id and (m.role='admin' or c.id=m.company_id);
  select id into open_event from public.tt_market_events where session_id=s.id and status='open';
  if m.role='admin' then
    scheduler:=tt_private.rehearsal_cron_active();
    select count(*) into used_events from public.tt_market_events where session_id=s.id;
    select count(*) into submitted from public.tt_market_decisions d where d.session_id=s.id and d.event_id=open_event;
  else
    select d.choice_no into decision from public.tt_market_decisions d
      where d.session_id=s.id and d.event_id=open_event and d.company_id=m.company_id;
    select coalesce(jsonb_agg(jsonb_build_array(o.id,o.expires_second) order by o.id),'[]'::jsonb)
      into offers from public.tt_opportunities o where o.session_id=s.id and o.company_id=m.company_id
      and o.status='offered' and o.expires_second>sec and s.status in ('running','paused','market_event');
    select coalesce(jsonb_agg(jsonb_build_array(x.opportunity_id,x.end_second) order by x.opportunity_id),'[]'::jsonb)
      into campaigns from public.tt_marketing x where x.session_id=s.id and x.company_id=m.company_id and x.end_second>sec;
  end if;
  -- This digest is a cache validator, not a credential. Scope includes authenticated identity and role.
  revision:=md5(jsonb_build_array(s.id,m.user_id,m.role,s.status,s.processed_tick,s.is_rehearsal,
    s.clock_anchor_at,s.elapsed_at_anchor_seconds,versions,open_event,decision,submitted,scheduler,used_events,offers,campaigns)::text);
  if p_revision is distinct from revision then
    payload:=public.tt_engine_snapshot(s.id);
  end if;
  return jsonb_build_object('revision',revision,'elapsed',sec,'status',s.status,
    'processedTick',s.processed_tick,'snapshot',payload);
end $$;
revoke all on function public.tt_sync_snapshot(uuid,text) from public,anon,authenticated;
grant execute on function public.tt_sync_snapshot(uuid,text) to authenticated;
update tt_private.schema_version set version=9 where singleton;
commit;
