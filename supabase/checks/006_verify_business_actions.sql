-- Run the whole transaction as postgres before enabling Cron or preparing a live rehearsal.
-- Uses real mapped Auth identities in rollback-only fixtures. Existing test names are allowed.
begin;
do $$
declare s uuid; a uuid; u uuid; u2 uuid;
begin
  if public.tt_schema_version()<>6 then raise exception 'Schema 6 required'; end if;
  if tt_private.rehearsal_cron_active() then raise exception 'Deactivate Cron first'; end if;
  select id into strict s from public.tt_sessions where status='waiting' and processed_tick=0 and elapsed_at_anchor_seconds=0;
  if (select count(*) from public.tt_companies where session_id=s and level=1 and cash_paise=100000000
        and cumulative_profit_paise=0)<>15
      or exists(select 1 from tt_private.action_receipts where session_id=s)
      or exists(select 1 from tt_private.tick_runs where session_id=s)
      or exists(select 1 from public.tt_production_lines where session_id=s and (enabled or batch_due_second is not null)) then
    raise exception 'Fresh waiting session required';
  end if;
  if has_function_privilege('anon','public.tt_business_action(uuid,uuid,text,jsonb)','execute')
    or has_function_privilege('authenticated','tt_private.action_int(jsonb,text,integer,integer)','execute')
    or has_function_privilege('authenticated','tt_private.rehearsal_cron_active()','execute')
    or has_table_privilege('authenticated','public.tt_workforce','UPDATE')
    or has_table_privilege('authenticated','public.tt_production_lines','UPDATE') then raise exception 'FAIL: privileges'; end if;
  select user_id into strict a from public.tt_memberships where session_id=s and role='admin';
  select m.user_id into strict u from public.tt_memberships m join public.tt_companies c on c.id=m.company_id where m.session_id=s and c.slot=1;
  select m.user_id into strict u2 from public.tt_memberships m join public.tt_companies c on c.id=m.company_id where m.session_id=s and c.slot=2;
  perform set_config('tt.test.session',s::text,true);
  perform set_config('tt.test.admin',a::text,true);
  perform set_config('tt.test.team',u::text,true);
  perform set_config('tt.test.team2',u2::text,true);
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.admin'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.admin'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  begin
    perform public.tt_business_action(s,gen_random_uuid(),'hire','{"department":"sales","quantity":1}');
    raise exception 'FAIL: admin action allowed';
  exception when insufficient_privilege then null;
  end;
  if public.tt_engine_snapshot(s)->>'schedulerActive'<>'false' then raise exception 'FAIL: scheduler flag'; end if;
  begin
    perform public.tt_engine_control(s,gen_random_uuid(),'start');
    raise exception 'FAIL: live start available';
  exception when raise_exception then
    if sqlerrm<>'Module 6 controls are limited to development rehearsals' then raise; end if;
  end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; j jsonb;
begin
  j:=public.tt_engine_snapshot(s);
  if jsonb_array_length(j->'companies')<>1 or jsonb_array_length(j->'workforce')<>3
    or jsonb_array_length(j->'workstations')<>3 or jsonb_array_length(j->'products')<>5 then raise exception 'FAIL: snapshot'; end if;
  begin
    perform public.tt_business_action(s,gen_random_uuid(),'set_line','{"line":1,"product":"earbuds","target":100}');
    raise exception 'FAIL: waiting action';
  exception when raise_exception then
    if sqlerrm<>'Business actions require a running competition' then raise; end if;
  end;
end $$;
reset role;
update public.tt_companies set name='M6 SQL Test '||slot where session_id=current_setting('tt.test.session')::uuid;
update public.tt_sessions set is_rehearsal=true where id=current_setting('tt.test.session')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.admin'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.admin'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  begin
    perform public.tt_engine_control(s,gen_random_uuid(),'start');
    raise exception 'FAIL: start with inactive scheduler';
  exception when raise_exception then
    if sqlerrm<>'Enable the 30-second engine Cron job first' then raise; end if;
  end;
end $$;
reset role;
-- Synthetic start, no scheduler activation.
update public.tt_sessions set status='running',started_at=clock_timestamp(),clock_anchor_at=clock_timestamp()
where id=current_setting('tt.test.session')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; req uuid:=gen_random_uuid(); x jsonb; y jsonb; item record;
begin
  for item in select * from (values
    ('set_line','{"line":1,"product":"laptop","target":100}'::jsonb,'Product is locked or unavailable'),
    ('set_line','{"line":3,"product":"earbuds","target":100}'::jsonb,'Production line unavailable'),
    ('set_line','{"line":1,"product":"earbuds","target":301}'::jsonb,'Invalid target'),
    ('hire','{"department":"sales","quantity":5}'::jsonb,'Employee limit reached'),
    ('hire','{"department":"sales","quantity":-1}'::jsonb,'Invalid quantity'),
    ('hire','{"department":"sales","quantity":1,"cash":0}'::jsonb,'Invalid hiring request'),
    ('move_staff','{"from":"sales","to":"production","quantity":4}'::jsonb,'Not enough employees in source department'),
    ('borrow','{}'::jsonb,'Loan only available below cash threshold'),
    ('set_price','{"product":"tablet","strategy":"standard"}'::jsonb,'Invalid or locked product/pricing')
  ) v(action,body,message) loop
    begin
      perform public.tt_business_action(s,gen_random_uuid(),item.action,item.body);
      raise exception 'FAIL: invalid action accepted';
    exception when raise_exception then if sqlerrm<>item.message then raise; end if;
    end;
  end loop;
  x:=public.tt_business_action(s,req,'hire','{"department":"sales","quantity":1}');
  y:=public.tt_business_action(s,req,'hire','{"quantity":1,"department":"sales"}');
  if x<>y or (x->>'cash')::bigint<>99500000 then raise exception 'FAIL: hire/retry'; end if;
  begin
    perform public.tt_business_action(s,req,'hire','{"department":"sales","quantity":2}');
    raise exception 'FAIL: changed payload retry';
  exception when raise_exception then if sqlerrm<>'Request ID already used' then raise; end if;
  end;
  perform public.tt_business_action(s,gen_random_uuid(),'move_staff','{"from":"sales","to":"production","quantity":1}');
  perform public.tt_business_action(s,gen_random_uuid(),'set_price','{"product":"earbuds","strategy":"premium"}');
  perform public.tt_business_action(s,gen_random_uuid(),'set_line','{"line":1,"product":"earbuds","target":100}');
  perform public.tt_business_action(s,gen_random_uuid(),'upgrade_machine','{"line":2,"level":1}');
  perform public.tt_business_action(s,gen_random_uuid(),'upgrade_workstation','{"department":"operations","level":1}');
  perform public.tt_business_action(s,gen_random_uuid(),'upgrade_company','{"level":1}');
  begin
    perform public.tt_business_action(s,gen_random_uuid(),'upgrade_company','{"level":1}');
    raise exception 'FAIL: duplicate pending upgrade';
  exception when raise_exception then if sqlerrm<>'Upgrade already in progress' then raise; end if;
  end;
  x:=public.tt_engine_snapshot(s);
  if (x->'companies'->0->>'cash')::bigint<>65500000 or jsonb_array_length(x->'upgrades')<>3
    or (x->'companies'->0->>'profit')::bigint<>-500000 then raise exception 'FAIL: upgrade accounting'; end if;
end $$;
reset role;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; c uuid; a timestamptz;
begin
  select id into strict c from public.tt_companies where session_id=s and slot=1;
  select clock_anchor_at into strict a from public.tt_sessions where id=s;
  if (select sum(employee_count) from public.tt_workforce where company_id=c)<>11
    or (select employee_count from public.tt_workforce where company_id=c and department='production')<>6 then raise exception 'FAIL: staff'; end if;
  if (select cash_paise from public.tt_companies where session_id=s and slot=2)<>100000000 then raise exception 'FAIL: other company changed'; end if;
  perform tt_private.engine_advance(s,a+interval '30 seconds',20);
  if (select batch_product_id from public.tt_production_lines where company_id=c and line_no=1) is distinct from 'earbuds' then raise exception 'FAIL: manufacturing'; end if;
  update public.tt_sessions set elapsed_at_anchor_seconds=30,clock_anchor_at=clock_timestamp() where id=s;
end $$;
set local role authenticated;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  perform public.tt_business_action(s,gen_random_uuid(),'set_line','{"line":1,"product":"smartphone","target":50}');
  perform public.tt_business_action(s,gen_random_uuid(),'stop_line','{"line":1}');
  if (public.tt_engine_snapshot(s)->'lines'->0->>'batchProduct') is distinct from 'earbuds' then raise exception 'FAIL: prepaid batch lost'; end if;
end $$;
reset role;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; c uuid; a timestamptz; due_at int;
begin
  select id into strict c from public.tt_companies where session_id=s and slot=1;
  select clock_anchor_at into strict a from public.tt_sessions where id=s;
  select max(due_second) into due_at from public.tt_upgrades where session_id=s and company_id=c;
  perform tt_private.engine_advance(s,a+make_interval(secs=>due_at-30),20);
  if (select level from public.tt_companies where id=c)<>2 or
     (select count(*) from public.tt_production_lines where company_id=c)<>3 or
     (select machine_level from public.tt_production_lines where company_id=c and line_no=2)<>2 or
     (select level from public.tt_workstations where company_id=c and department='operations')<>2 or
     (select units_sold from public.tt_inventory where company_id=c and product_id='earbuds')<>60 then raise exception 'FAIL: completion or preserved batch'; end if;
  update public.tt_sessions set elapsed_at_anchor_seconds=due_at,clock_anchor_at=clock_timestamp() where id=s;
  -- Artificial hardship for second company; ledger records fixture separately.
  select id into strict c from public.tt_companies where session_id=s and slot=2;
  perform tt_private.engine_post(s,c,due_at,'fixture:hardship','fixture',-95000000,0,0,'Rollback fixture');
end $$;
set local role authenticated;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  perform public.tt_business_action(s,gen_random_uuid(),'set_line','{"line":3,"product":"tablet","target":100}');
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team2'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team2'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; req uuid:=gen_random_uuid(); x jsonb;
begin
  begin
    perform public.tt_business_action(s,gen_random_uuid(),'upgrade_company','{"level":1}');
    raise exception 'FAIL: unaffordable upgrade';
  exception when raise_exception then if sqlerrm<>'Insufficient cash' then raise; end if;
  end;
  x:=public.tt_business_action(s,req,'borrow','{}');
  if x<>public.tt_business_action(s,req,'borrow','{}') or (x->>'cash')::bigint<>25000000 then raise exception 'FAIL: loan/retry'; end if;
  if (public.tt_engine_snapshot(s)->'loan'->>'outstanding')::bigint<>22000000
    or (public.tt_engine_snapshot(s)->'companies'->0->>'profit')::bigint<>-2000000 then raise exception 'FAIL: loan accounting'; end if;
  perform public.tt_business_action(s,gen_random_uuid(),'repay','{}');
  x:=public.tt_engine_snapshot(s);
  if (x->'loan'->>'outstanding')::bigint<>0 or (x->'companies'->0->>'cash')::bigint<>3000000
    or (x->'companies'->0->>'profit')::bigint<>-2000000 then raise exception 'FAIL: repayment'; end if;
  begin
    perform public.tt_business_action(s,gen_random_uuid(),'borrow','{}');
    raise exception 'FAIL: repeat loan';
  exception when raise_exception then if sqlerrm<>'Emergency loan already used' then raise; end if;
  end;
end $$;
reset role;
update public.tt_sessions set status='paused',clock_anchor_at=null where id=current_setting('tt.test.session')::uuid;
set local role authenticated;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  begin
    perform public.tt_business_action(s,gen_random_uuid(),'hire','{"department":"production","quantity":1}');
    raise exception 'FAIL: paused action';
  exception when raise_exception then if sqlerrm<>'Business actions require a running competition' then raise; end if;
  end;
end $$;
reset role;
-- Market/finished gates and end-of-game loan cutoff are tested with synthetic clocks,
-- bypassing past ticks ONLY in rollback fixtures.
update public.tt_sessions set status='running',processed_tick=170,elapsed_at_anchor_seconds=5100,clock_anchor_at=clock_timestamp()
where id=current_setting('tt.test.session')::uuid;
set local role authenticated;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  begin
    perform public.tt_business_action(s,gen_random_uuid(),'borrow','{}');
    raise exception 'FAIL: final loan';
  exception when raise_exception then if sqlerrm<>'Loan unavailable in final five minutes' then raise; end if;
  end;
end $$;
reset role;
update public.tt_sessions set status='market_event',clock_anchor_at=clock_timestamp() where id=current_setting('tt.test.session')::uuid;
set local role authenticated;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  begin
    perform public.tt_business_action(s,gen_random_uuid(),'stop_line','{"line":1}');
    raise exception 'FAIL: market action';
  exception when raise_exception then if sqlerrm<>'Business actions require a running competition' then raise; end if;
  end;
end $$;
reset role;
rollback;
select 'PASS: team isolation, invalid inputs, request retries, staff/pricing/production, capital upgrades and unlocking, loan accounting/retry/cutoff, waiting/pause/market gates; rolled back' as result;
