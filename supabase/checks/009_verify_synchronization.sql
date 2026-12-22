-- Rollback-only verification, fresh waiting session with Cron OFF.
begin;
do $$
declare sid uuid; a uuid; t1 uuid; t2 uuid;
begin
  if public.tt_schema_version()<>9 or tt_private.rehearsal_cron_active() then raise exception 'Schema 9 and Cron OFF required'; end if;
  select id into strict sid from public.tt_sessions where status='waiting' and processed_tick=0 and elapsed_at_anchor_seconds=0;
  if exists(select 1 from public.tt_market_events where session_id=sid)
    or exists(select 1 from tt_private.action_receipts where session_id=sid) then raise exception 'Fresh waiting session required'; end if;
  if has_function_privilege('anon','public.tt_sync_snapshot(uuid,text)','execute')
    or not has_function_privilege('authenticated','public.tt_sync_snapshot(uuid,text)','execute') then raise exception 'FAIL: permissions'; end if;
  select user_id into strict a from public.tt_memberships where session_id=sid and role='admin';
  select m.user_id into strict t1 from public.tt_memberships m join public.tt_companies c on c.id=m.company_id and c.session_id=m.session_id where m.session_id=sid and c.slot=1;
  select m.user_id into strict t2 from public.tt_memberships m join public.tt_companies c on c.id=m.company_id and c.session_id=m.session_id where m.session_id=sid and c.slot=2;
  perform set_config('tt.sync.sid',sid::text,true);
  perform set_config('tt.sync.admin',a::text,true);
  perform set_config('tt.sync.team1',t1::text,true);
  perform set_config('tt.sync.team2',t2::text,true);
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.sync.team1'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.sync.team1'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.sync.sid')::uuid; a jsonb; b jsonb;
begin
  a:=public.tt_sync_snapshot(sid,null);
  if jsonb_array_length(a->'snapshot'->'companies') is distinct from 1
     or (a->'snapshot')?'marketTemplates' or a->>'status' is distinct from 'waiting'
     or a->'snapshot' is distinct from public.tt_engine_snapshot(sid) then raise exception 'FAIL: full snapshot scope/equivalence'; end if;
  b:=public.tt_sync_snapshot(sid,a->>'revision');
  if b->'snapshot' is distinct from 'null'::jsonb or b->>'revision' is distinct from a->>'revision' then raise exception 'FAIL: lightweight refresh'; end if;
  perform set_config('tt.sync.rev1',a->>'revision',true);
  begin
    perform public.tt_sync_snapshot(gen_random_uuid(),null);
    raise exception 'FAIL: unauthorized session';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.sync.team2'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.sync.team2'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.sync.sid')::uuid; a jsonb;
begin
  a:=public.tt_sync_snapshot(sid,current_setting('tt.sync.rev1'));
  if a->'snapshot'='null'::jsonb or a->>'revision'=current_setting('tt.sync.rev1')
    or (a->'snapshot'->'companies'->0->>'slot')::int is distinct from 2 then raise exception 'FAIL: cross-team token isolation'; end if;
  perform set_config('tt.sync.rev2',a->>'revision',true);
end $$;
reset role;
update public.tt_companies set state_version=state_version+1
where session_id=current_setting('tt.sync.sid')::uuid and slot=1;
set local role authenticated;
do $$
declare a jsonb;
begin
  a:=public.tt_sync_snapshot(current_setting('tt.sync.sid')::uuid,current_setting('tt.sync.rev2'));
  if a->'snapshot' is distinct from 'null'::jsonb then raise exception 'FAIL: other team state affects own token'; end if;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.sync.team1'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.sync.team1'),'role','authenticated')::text,true);
do $$
declare a jsonb;
begin
  a:=public.tt_sync_snapshot(current_setting('tt.sync.sid')::uuid,current_setting('tt.sync.rev1'));
  if a->'snapshot' is null or a->'snapshot'='null'::jsonb then raise exception 'FAIL: own revision invalidation'; end if;
  perform set_config('tt.sync.rev1',a->>'revision',true);
end $$;
reset role;
-- Synthetic real-time coordinates, not a live rehearsal. Future anchor prevents drift in SQL fixture.
update public.tt_companies set name='M11 sync test '||slot,state_version=state_version+1 where session_id=current_setting('tt.sync.sid')::uuid;
update public.tt_sessions set is_rehearsal=true,status='running',started_at=clock_timestamp(),clock_anchor_at=clock_timestamp()+interval '1 hour',elapsed_at_anchor_seconds=60
where id=current_setting('tt.sync.sid')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.sync.admin'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.sync.admin'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.sync.sid')::uuid; eid uuid; a jsonb;
begin
  eid:=public.tt_market_trigger(sid,'festival_rush');
  a:=public.tt_sync_snapshot(sid,null);
  if jsonb_array_length(a->'snapshot'->'companies') is distinct from 15 or
     jsonb_array_length(a->'snapshot'->'marketTemplates') is distinct from 15 or
     a->'snapshot'->'marketEvent'->>'id' is distinct from eid::text or
     (a->'snapshot'->>'marketSubmitted')::int is distinct from 0 then raise exception 'FAIL: admin live market'; end if;
  perform set_config('tt.sync.event',eid::text,true);
  perform set_config('tt.sync.adminrev',a->>'revision',true);
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.sync.team1'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.sync.team1'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.sync.sid')::uuid; eid uuid:=current_setting('tt.sync.event')::uuid; a jsonb; b jsonb;
begin
  a:=public.tt_sync_snapshot(sid,current_setting('tt.sync.rev1'));
  if a->>'status' is distinct from 'market_event' or a->'snapshot'->'marketEvent'->>'id' is distinct from eid::text or
    jsonb_array_length(a->'snapshot'->'marketEvent'->'options') is distinct from 3 then raise exception 'FAIL: market announcement invalidation'; end if;
  perform public.tt_market_submit(sid,eid,1);
  b:=public.tt_sync_snapshot(sid,a->>'revision');
  if (b->'snapshot'->'marketEvent'->>'submittedChoice')::int is distinct from 1 then raise exception 'FAIL: choice invalidation'; end if;
  perform set_config('tt.sync.rev1',b->>'revision',true);
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.sync.admin'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.sync.admin'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.sync.sid')::uuid; a jsonb;
begin
  a:=public.tt_sync_snapshot(sid,current_setting('tt.sync.adminrev'));
  if (a->'snapshot'->>'marketSubmitted')::int is distinct from 1 then raise exception 'FAIL: admin count invalidation'; end if;
end $$;
reset role;
-- Pause simply as a rollback fixture; normal pause uses admin RPC.
update public.tt_sessions set status='paused',clock_anchor_at=null,elapsed_at_anchor_seconds=65 where id=current_setting('tt.sync.sid')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.sync.team1'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.sync.team1'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.sync.sid')::uuid; a jsonb; b jsonb;
begin
  a:=public.tt_sync_snapshot(sid,current_setting('tt.sync.rev1'));
  if a->>'status' is distinct from 'paused' or (a->>'elapsed')::int is distinct from 65
    or a->'snapshot'->'marketEvent'->>'id' is distinct from current_setting('tt.sync.event') then raise exception 'FAIL: paused market'; end if;
  b:=public.tt_sync_snapshot(sid,a->>'revision');
  if b->'snapshot' is distinct from 'null'::jsonb or (b->>'elapsed')::int is distinct from 65 then raise exception 'FAIL: frozen clock'; end if;
  perform set_config('tt.sync.pausedrev',a->>'revision',true);
end $$;
reset role;
-- Synthetic deadline, then normal engine resolution in this rollback transaction.
update public.tt_sessions s set status='market_event',clock_anchor_at=clock_timestamp()+interval '1 hour',elapsed_at_anchor_seconds=e.deadline_second
from public.tt_market_events e where s.id=current_setting('tt.sync.sid')::uuid and e.session_id=s.id and e.status='open';
select tt_private.engine_advance(current_setting('tt.sync.sid')::uuid,clock_timestamp(),20);
set local role authenticated;
do $$
declare a jsonb;
begin
  a:=public.tt_sync_snapshot(current_setting('tt.sync.sid')::uuid,current_setting('tt.sync.pausedrev'));
  if a->>'status' is distinct from 'running' or a->'snapshot'->'marketEvent' is distinct from 'null'::jsonb
    or a->'snapshot'->'marketResult'->>'id' is distinct from current_setting('tt.sync.event')
    or (a->>'processedTick')::int<4 then raise exception 'FAIL: market settlement/tick invalidation'; end if;
end $$;
reset role;
rollback;
select 'PASS: conditional full/light snapshots, scope, opponent isolation, state revision, market announcement/choice/admin count, paused clock, settlement/tick; rolled back' as result;
