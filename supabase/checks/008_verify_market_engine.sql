-- Rollback-only test. Use a fresh schema 8 waiting session with Cron OFF.
begin;
do $$
declare sid uuid; admin_id uuid; team1 uuid; team2 uuid; team3 uuid; c1 uuid; c2 uuid; c3 uuid;
begin
  if public.tt_schema_version()<>8 then raise exception 'Schema 8 required'; end if;
  if tt_private.rehearsal_cron_active() then raise exception 'Deactivate Cron first'; end if;
  select id into strict sid from public.tt_sessions where status='waiting' and processed_tick=0 and elapsed_at_anchor_seconds=0;
  if exists(select 1 from public.tt_market_events where session_id=sid)
    or exists(select 1 from tt_private.tick_runs where session_id=sid)
    or exists(select 1 from tt_private.npc_schedule where session_id=sid)
    or exists(select 1 from tt_private.action_receipts where session_id=sid) then raise exception 'Fresh waiting session required'; end if;
  if (select count(*) from tt_private.market_templates)<>15 or
     (select count(*) from tt_private.market_template_options)<>45 or
     exists(select 1 from tt_private.market_template_options where choice_no=3 and ((effect_spec->>'fee')::bigint<>0 or (effect_spec->>'reward')::bigint<>0 or effect_spec->>'metric'<>'none')) then
    raise exception 'FAIL: catalogue/default safety';
  end if;
  if has_table_privilege('authenticated','tt_private.market_templates','SELECT')
    or has_table_privilege('authenticated','public.tt_market_decisions','INSERT')
    or has_function_privilege('authenticated','tt_private.market_resolve(uuid,uuid)','execute')
    or has_function_privilege('anon','public.tt_market_submit(uuid,uuid,integer)','execute') then raise exception 'FAIL: market privileges'; end if;
  select user_id into strict admin_id from public.tt_memberships where session_id=sid and role='admin';
  select id into strict c1 from public.tt_companies where session_id=sid and slot=1;
  select id into strict c2 from public.tt_companies where session_id=sid and slot=2;
  select id into strict c3 from public.tt_companies where session_id=sid and slot=3;
  select user_id into strict team1 from public.tt_memberships where session_id=sid and company_id=c1;
  select user_id into strict team2 from public.tt_memberships where session_id=sid and company_id=c2;
  select user_id into strict team3 from public.tt_memberships where session_id=sid and company_id=c3;
  perform set_config('tt.test.session',sid::text,true); perform set_config('tt.test.admin',admin_id::text,true);
  perform set_config('tt.test.team1',team1::text,true); perform set_config('tt.test.team2',team2::text,true);
  perform set_config('tt.test.team3',team3::text,true);
  perform set_config('tt.test.c1',c1::text,true); perform set_config('tt.test.c2',c2::text,true);
  perform set_config('tt.test.c3',c3::text,true);
  update public.tt_companies set name='M10 Test '||slot where session_id=sid;
  update public.tt_sessions set is_rehearsal=true,status='running',started_at=clock_timestamp(),
    clock_anchor_at=clock_timestamp()+interval '1 hour',elapsed_at_anchor_seconds=360 where id=sid;
  perform tt_private.npc_enqueue(sid,1,0);
  update tt_private.npc_schedule set due_second=360,kind='marketing',research_type=null,product_order=array['earbuds','smartwatch','smartphone','tablet','laptop'] where session_id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  -- deterministic eligibility fixture, unaffected by automatic operations
  update public.tt_workforce set employee_count=5 where session_id=sid and company_id=c2 and department='sales';
  update public.tt_production_lines set enabled=true,product_id='earbuds',inventory_target=100 where session_id=sid and company_id=c1 and line_no=1;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team1'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team1'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid;
begin
  begin
    perform public.tt_market_trigger(sid,'festival_rush');
    raise exception 'FAIL: team triggered market';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.admin'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.admin'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; eid uuid; j jsonb;
begin
  eid:=public.tt_market_trigger(sid,'festival_rush');
  perform set_config('tt.test.event',eid::text,true);
  if public.tt_market_trigger(sid,'festival_rush')<>eid then raise exception 'FAIL: trigger retry'; end if;
  begin
    perform public.tt_market_trigger(sid,'quality_alert');
    raise exception 'FAIL: overlap allowed';
  exception when raise_exception then if sqlerrm<>'Market launch requires running competition' then raise; end if; end;
  j:=public.tt_engine_snapshot(sid);
  if j->>'status'<>'market_event' or jsonb_array_length(j->'marketTemplates')<>15 or
    jsonb_array_length(j->'marketEvent'->'options')<>3 or
    (j->'marketEvent'->>'deadline')::integer-(j->'marketEvent'->>'start')::integer<>60 then raise exception 'FAIL: admin snapshot'; end if;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team1'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team1'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; eid uuid:=current_setting('tt.test.event')::uuid; j jsonb; x jsonb;
begin
  j:=public.tt_engine_snapshot(sid);
  if j?'marketTemplates' or j->'marketEvent'->>'id'<>eid::text or jsonb_array_length(j->'companies')<>1 then raise exception 'FAIL: player scope'; end if;
  if (j->'advisorOffer'->>'expires')::integer is distinct from 540 then raise exception 'FAIL: advisor extension'; end if;
  x:=public.tt_market_submit(sid,eid,1);
  if x<>public.tt_market_submit(sid,eid,1) then raise exception 'FAIL: decision retry'; end if;
  begin
    perform public.tt_market_submit(sid,eid,2);
    raise exception 'FAIL: changed locked choice';
  exception when raise_exception then if sqlerrm<>'Decision already finalized' then raise; end if; end;
  begin
    perform public.tt_business_action(sid,gen_random_uuid(),'hire','{"department":"sales","quantity":1}'::jsonb);
    raise exception 'FAIL: business action during market';
  exception when raise_exception then if sqlerrm<>'Business actions require a running competition' then raise; end if; end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team2'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team2'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; eid uuid:=current_setting('tt.test.event')::uuid; j jsonb;
begin
  j:=public.tt_engine_snapshot(sid);
  if j->'marketEvent'->>'submittedChoice' is not null or exists(select 1 from public.tt_market_decisions where session_id=sid) then raise exception 'FAIL: exposed opponent decision'; end if;
  perform public.tt_market_submit(sid,eid,2);
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team3'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team3'),'role','authenticated')::text,true);
do $$ begin
  perform public.tt_market_submit(current_setting('tt.test.session')::uuid,current_setting('tt.test.event')::uuid,2);
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.admin'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.admin'),'role','authenticated')::text,true);
do $$ begin
  if public.tt_engine_control(current_setting('tt.test.session')::uuid,gen_random_uuid(),'pause')<>'paused' then raise exception 'FAIL: admin market pause'; end if;
end $$;
reset role;
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; eid uuid:=current_setting('tt.test.event')::uuid;
  e public.tt_market_events%rowtype; c1 uuid:=current_setting('tt.test.c1')::uuid;
begin
  select * into strict e from public.tt_market_events where id=eid;
  if (select status from public.tt_market_events where id=eid)<>'open' then raise exception 'FAIL: pause lost event'; end if;
  perform tt_private.engine_advance(sid,clock_timestamp()+interval '90 seconds',20);
  if (select status from public.tt_market_events where id=eid)<>'open' then raise exception 'FAIL: pause freeze'; end if;
  -- Test fixture resumes directly because the real resume RPC requires enabled Cron.
  update public.tt_sessions set status='market_event',elapsed_at_anchor_seconds=e.deadline_second-1,clock_anchor_at=clock_timestamp()+interval '1 hour' where id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if (select status from public.tt_market_events where id=eid)<>'open'
    or (select processed_tick from public.tt_sessions where id=sid)<>(e.deadline_second-1)/30
    or not exists(select 1 from public.tt_transactions where session_id=sid and company_id=c1 and kind='batch_purchase')
    then raise exception 'FAIL: scheduled production or early resolution'; end if;
  update public.tt_sessions set status='paused',clock_anchor_at=null where id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp()+interval '90 seconds',20);
  if (select status from public.tt_market_events where id=eid)<>'open' then raise exception 'FAIL: pause freeze'; end if;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team1'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team1'),'role','authenticated')::text,true);
do $$ begin
  if public.tt_engine_snapshot(current_setting('tt.test.session')::uuid)->'marketEvent'->>'id' is null then raise exception 'FAIL: paused event snapshot'; end if;
end $$;
reset role;
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; eid uuid:=current_setting('tt.test.event')::uuid; u uuid;
begin
  select m.user_id into strict u from public.tt_memberships m join public.tt_companies c
    on c.session_id=m.session_id and c.id=m.company_id where m.session_id=sid and c.slot=4;
  perform set_config('tt.test.team4',u::text,true);
  update public.tt_sessions set status='market_event',elapsed_at_anchor_seconds=(select deadline_second from public.tt_market_events where id=eid),
    clock_anchor_at=clock_timestamp()+interval '1 hour' where id=sid;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team4'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team4'),'role','authenticated')::text,true);
do $$ begin
  begin
    perform public.tt_market_submit(current_setting('tt.test.session')::uuid,current_setting('tt.test.event')::uuid,1);
    raise exception 'FAIL: late choice accepted';
  exception when raise_exception then if sqlerrm<>'Market decision window is closed or paused' then raise; end if; end;
end $$;
reset role;
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; eid uuid:=current_setting('tt.test.event')::uuid;
  e public.tt_market_events%rowtype; c1 uuid:=current_setting('tt.test.c1')::uuid;
  c2 uuid:=current_setting('tt.test.c2')::uuid; c3 uuid:=current_setting('tt.test.c3')::uuid;
  j jsonb;
begin
  select * into strict e from public.tt_market_events where id=eid;
  -- Simulate resume at exact deadline while Cron is disabled; real RPC requires active Cron.
  update public.tt_sessions set status='market_event',elapsed_at_anchor_seconds=e.deadline_second,clock_anchor_at=clock_timestamp()+interval '1 hour' where id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if (select status from public.tt_sessions where id=sid)<>'running'
    or (select status from public.tt_market_events where id=eid)<>'resolved'
    or (select count(*) from public.tt_market_decisions where event_id=eid and resolved_second=e.deadline_second)<>15
    or (select count(*) from public.tt_market_decisions where event_id=eid and timed_out)<>12 then raise exception 'FAIL: resolution/defaults'; end if;
  select outcome into strict j from public.tt_market_decisions where event_id=eid and company_id=c1;
  if (j->>'cashDelta')::bigint<>-1800000 or (j->>'satisfactionDelta')::integer<>4 then raise exception 'FAIL: paid effect'; end if;
  select outcome into strict j from public.tt_market_decisions where event_id=eid and company_id=c2;
  if (j->>'cashDelta')::bigint<>1200000 or (j->>'appliedChoice')::integer<>2 then raise exception 'FAIL: eligible reward'; end if;
  select outcome into strict j from public.tt_market_decisions where event_id=eid and company_id=c3;
  if not (j->>'fallback')::boolean or (j->>'appliedChoice')::integer<>3 or (j->>'cashDelta')::bigint<>0 then raise exception 'FAIL: fallback'; end if;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if (select count(*) from public.tt_transactions where session_id=sid and idempotency_key='market:'||eid::text)<>2 then raise exception 'FAIL: duplicate ledger entries'; end if;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team1'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team1'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; eid uuid:=current_setting('tt.test.event')::uuid; j jsonb;
begin
  j:=public.tt_engine_snapshot(sid);
  if j->>'marketEvent' is not null or j->'marketResult'->>'id'<>eid::text
    or (select count(*) from public.tt_market_decisions where event_id=eid)<>1 then raise exception 'FAIL: private outcome'; end if;
end $$;
reset role;
rollback;
select 'PASS: catalogue, role gates, shared deadline, retry, isolation, advisor extension, scheduled production, pause, resolution, defaults, conditional outcomes, ledger; rolled back' as result;
