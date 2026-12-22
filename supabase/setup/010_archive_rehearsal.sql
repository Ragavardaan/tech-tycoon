-- OPTIONAL DEVELOPMENT ONLY. Run only AFTER finishing browser rehearsal and
-- pausing via admin (or after natural finish), with Cron turned OFF.
-- Archives marked rehearsal; never deletes or overwrites history, or touches Auth accounts.
-- Restores default 15 teams and 90 minutes (extra Auth accounts remain available).
-- Creates an unnamed fresh waiting session using the trusted Module 4 initializer.
-- This is a privileged SQL tool, NOT the normal competition reset mechanism.
begin;
do $$
declare s public.tt_sessions%rowtype; a uuid; teams uuid[]; child uuid;
begin
  if public.tt_schema_version()<>10 then raise exception 'Schema 10 required'; end if;
  if tt_private.rehearsal_cron_active() then raise exception 'Deactivate engine Cron first'; end if;
  perform pg_advisory_xact_lock(704001);
  select * into strict s from public.tt_sessions order by created_at desc,id desc limit 1 for update;
  if not s.is_rehearsal or s.name<>'Tech Tycoon - M12 Rehearsal'
    or s.status not in ('waiting','paused','finished')
    or exists(select 1 from public.tt_results where session_id=s.id)
    or exists(select 1 from public.tt_market_events where session_id=s.id and status='open') then
    raise exception 'Only latest stopped, unpublished Module 12 rehearsal may be archived';
  end if;
  select user_id into strict a from public.tt_memberships where session_id=s.id and role='admin';
  select array_agg(m.user_id order by c.slot) into teams from public.tt_memberships m
    join public.tt_companies c on c.session_id=m.session_id and c.id=m.company_id
    where m.session_id=s.id and m.role='team' and c.slot<=15;
  update public.tt_sessions set status='finished',clock_anchor_at=null,finished_at=coalesce(finished_at,clock_timestamp())
    where id=s.id;
  update public.tt_opportunities set status='expired' where session_id=s.id and status='offered';
  child:=tt_private.create_waiting_session(a,teams,'Tech Tycoon - Development Rehearsal',s.id);
  insert into tt_private.admin_audit(session_id,actor_id,request_id,action_name,details)
    values(s.id,a,gen_random_uuid(),'archive_development_rehearsal',jsonb_build_object('new_session_id',child));
end $$;
commit;
select s.id,s.status,s.is_rehearsal,s.duration_seconds,s.processed_tick,count(c.id) as companies,count(c.name) as registered
from public.tt_sessions s join public.tt_companies c on c.session_id=s.id
where s.status='waiting' group by s.id;
