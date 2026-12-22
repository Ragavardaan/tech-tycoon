-- Rollback-only. Requires clean 15-team waiting session, Cron OFF, confirmed team16/team17 Auth users.
-- Simulated late tick fixtures exercise boundaries without waiting 120 real minutes.
begin;
do $$
declare s public.tt_sessions%rowtype; a uuid; t uuid;
begin
  if public.tt_schema_version()<>10 or tt_private.rehearsal_cron_active() then raise exception 'Schema 10 and Cron OFF required'; end if;
  select * into strict s from public.tt_sessions where status='waiting' and processed_tick=0 and elapsed_at_anchor_seconds=0;
  if s.is_rehearsal or (select count(*) from public.tt_companies where session_id=s.id and name is null)<>15 then
    raise exception 'Fresh default waiting session with 15 unnamed teams required'; end if;
  if (select count(*) from auth.users where lower(email) in ('team16@techtycoon.example','team17@techtycoon.example') and email_confirmed_at is not null and deleted_at is null)<>2 then
    raise exception 'Create and confirm team16 and team17 in Authentication first'; end if;
  if has_function_privilege('authenticated','tt_private.initialize_team(uuid,uuid,integer)','execute')
    or has_function_privilege('anon','public.tt_engine_control(uuid,uuid,text)','execute') then raise exception 'FAIL: private privilege'; end if;
  select user_id into strict a from public.tt_memberships where session_id=s.id and role='admin';
  select m.user_id into strict t from public.tt_memberships m join public.tt_companies c on c.session_id=m.session_id and c.id=m.company_id where m.session_id=s.id and c.slot=1;
  perform set_config('tt.m12.sid',s.id::text,true);
  perform set_config('tt.m12.admin',a::text,true);
  perform set_config('tt.m12.team',t::text,true);
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.m12.team'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.m12.team'),'role','authenticated')::text,true);
do $$
begin
  begin
    perform public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'duration:60');
    raise exception 'FAIL: team changed duration';
  exception when insufficient_privilege then null; end;
  begin
    perform public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'add_team16');
    raise exception 'FAIL: team added slots';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.m12.admin'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.m12.admin'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.m12.sid')::uuid; a jsonb; b jsonb; req uuid:=gen_random_uuid();
begin
  a:=public.tt_sync_snapshot(sid,null);
  perform public.tt_engine_control(sid,req,'duration:120');
  perform public.tt_engine_control(sid,req,'duration:120');
  b:=public.tt_sync_snapshot(sid,a->>'revision');
  if (b->'snapshot'->>'durationSeconds')::int is distinct from 7200 then raise exception 'FAIL: duration revision'; end if;
  begin
    perform public.tt_engine_control(sid,gen_random_uuid(),'duration:14');
    raise exception 'FAIL: invalid duration accepted';
  exception when raise_exception then if sqlerrm not like 'Choose 15%' then raise; end if; end;
  begin
    perform public.tt_engine_control(sid,gen_random_uuid(),'add_team17');
    raise exception 'FAIL: out of order slot';
  exception when raise_exception then if sqlerrm not like 'Extra teams must%' then raise; end if; end;
  req:=gen_random_uuid();
  perform public.tt_engine_control(sid,req,'add_team16');
  perform public.tt_engine_control(sid,req,'add_team16');
  perform public.tt_engine_control(sid,gen_random_uuid(),'add_team17');
  b:=public.tt_sync_snapshot(sid,null);
  if jsonb_array_length(b->'snapshot'->'companies')<>17 then raise exception 'FAIL: extra slots'; end if;
  begin
    perform public.tt_engine_control(sid,gen_random_uuid(),'add_team17');
    raise exception 'FAIL: duplicate slot';
  exception when raise_exception then if sqlerrm not like 'Extra teams must%' then raise; end if; end;
end $$;
reset role;
do $$
declare sid uuid:=current_setting('tt.m12.sid')::uuid;
begin
  if (select count(*) from public.tt_companies where session_id=sid and cash_paise=100000000 and level=1 and satisfaction=70)<>17
    or (select count(*) from public.tt_memberships where session_id=sid)<>18
    or (select count(*) from public.tt_inventory where session_id=sid)<>85
    or (select count(*) from public.tt_production_lines where session_id=sid)<>34
    or (select count(*) from public.tt_workforce where session_id=sid)<>51
    or (select count(*) from public.tt_workstations where session_id=sid)<>51
    or (select count(*) from public.tt_transactions where session_id=sid)<>17 then raise exception 'FAIL: equal initialization'; end if;
  perform set_config('tt.m12.extra',(select user_id::text from public.tt_memberships m join public.tt_companies c on c.id=m.company_id and c.session_id=m.session_id where m.session_id=sid and c.slot=17),true);
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.m12.extra'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.m12.extra'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.m12.sid')::uuid; a jsonb;
begin
  a:=public.tt_sync_snapshot(sid,null);
  if jsonb_array_length(a->'snapshot'->'companies')<>1 or (a->'snapshot'->'companies'->0->>'slot')::int<>17 then raise exception 'FAIL: extra team isolation'; end if;
  perform public.tt_register_company_name(sid,'Module 12 Extra 17');
end $$;
reset role;
-- Transactional scheduler toggle only; it is never committed or visible to a separate Cron transaction.
select cron.alter_job(job_id := (select jobid from cron.job where jobname='tech-tycoon-engine-30s'), active := true);
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.m12.admin'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.m12.admin'),'role','authenticated')::text,true);
do $$
begin
  begin
    perform public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'start');
    raise exception 'FAIL: unregistered start';
  exception when raise_exception then if sqlerrm not like 'All assigned companies%' then raise; end if; end;
end $$;
reset role;
update public.tt_companies set name='Module 12 Test '||slot,state_version=state_version+1 where session_id=current_setting('tt.m12.sid')::uuid and name is null;
-- Test shorter natural finish with transaction savepoint.
savepoint short_game;
set local role authenticated;
select public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'duration:15');
select public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'start');
reset role;
update public.tt_sessions set elapsed_at_anchor_seconds=900,processed_tick=29,clock_anchor_at=clock_timestamp()+interval '1 hour' where id=current_setting('tt.m12.sid')::uuid;
do $$
declare sid uuid:=current_setting('tt.m12.sid')::uuid;
begin
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if not exists(select 1 from public.tt_sessions where id=sid and status='finished' and processed_tick=30 and elapsed_at_anchor_seconds=900) then raise exception 'FAIL: short natural finish'; end if;
end $$;
rollback to savepoint short_game;
-- Extended competition and official controls.
set local role authenticated;
select public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'start');
do $$
declare sid uuid:=current_setting('tt.m12.sid')::uuid;
begin
  begin
    perform public.tt_engine_control(sid,gen_random_uuid(),'duration:60');
    raise exception 'FAIL: changed duration after start';
  exception when raise_exception then if sqlerrm not like 'Settings locked%' then raise; end if; end;
  begin
    perform public.tt_engine_control(sid,gen_random_uuid(),'add_team17');
    raise exception 'FAIL: added after start';
  exception when raise_exception then if sqlerrm not like 'Settings locked%' then raise; end if; end;
end $$;
reset role;
update public.tt_sessions set elapsed_at_anchor_seconds=5700,processed_tick=189,clock_anchor_at=clock_timestamp()+interval '1 hour' where id=current_setting('tt.m12.sid')::uuid;
set local role authenticated;
select public.tt_market_trigger(current_setting('tt.m12.sid')::uuid,'festival_rush');
select public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'pause');
do $$
declare sid uuid:=current_setting('tt.m12.sid')::uuid; a jsonb;
begin
  a:=public.tt_sync_snapshot(sid,null);
  if a->>'status'<>'paused' or (a->>'processedTick')::int<190 or (a->>'elapsed')::int<5700 then raise exception 'FAIL: extended game pause'; end if;
  begin
    perform public.tt_engine_control(sid,gen_random_uuid(),'finish');
    raise exception 'FAIL: finish with unresolved market';
  exception when raise_exception then if sqlerrm not like 'Pause the competition%' then raise; end if; end;
end $$;
select public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'resume');
reset role;
-- Move only test clock; process market settlement and final tick.
update public.tt_sessions set elapsed_at_anchor_seconds=5760,clock_anchor_at=clock_timestamp()+interval '1 hour' where id=current_setting('tt.m12.sid')::uuid;
do $$
declare sid uuid:=current_setting('tt.m12.sid')::uuid;
begin
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if (select count(*) from public.tt_market_decisions where session_id=sid and timed_out and resolved_second is not null)<>17 then raise exception 'FAIL: extended market settlement'; end if;
end $$;
savepoint early_finish;
set local role authenticated;
select public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'pause');
select public.tt_engine_control(current_setting('tt.m12.sid')::uuid,gen_random_uuid(),'finish');
do $$ begin
  if public.tt_sync_snapshot(current_setting('tt.m12.sid')::uuid,null)->>'status'<>'finished' then raise exception 'FAIL: early finish'; end if;
end $$;
reset role;
rollback to savepoint early_finish;
update public.tt_sessions set elapsed_at_anchor_seconds=7200,processed_tick=239,clock_anchor_at=clock_timestamp()+interval '1 hour' where id=current_setting('tt.m12.sid')::uuid;
do $$
declare sid uuid:=current_setting('tt.m12.sid')::uuid;
begin
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if not exists(select 1 from public.tt_sessions where id=sid and status='finished' and processed_tick=240 and elapsed_at_anchor_seconds=7200) then raise exception 'FAIL: extended natural finish'; end if;
end $$;
rollback;
select 'PASS: role gates, duration sync, 17-team initialization/isolation, registration gate, official controls, short and extended finish, extended market, early finish; rolled back' as result;
