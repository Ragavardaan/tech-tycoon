-- DEVELOPMENT ONLY. Run full query as postgres, BEFORE scheduling Cron.
-- Everything (including temporary team names, simulated time, audit and ledger) rolls back.
begin;
do $$
declare s uuid; a uuid; u uuid;
begin
  if public.tt_schema_version()<>5 then raise exception 'Schema 5 required'; end if;
  select id into strict s from public.tt_sessions where status='waiting' and processed_tick=0;
  if (select count(*) from public.tt_companies where session_id=s and name is null
      and cash_paise=100000000 and level=1 and cumulative_profit_paise=0)<>15 then
    raise exception 'Expected 15 fresh unnamed companies. Clear development names first.';
  end if;
  if exists(select 1 from tt_private.tick_runs where session_id=s)
    or exists(select 1 from public.tt_production_lines where session_id=s and (enabled or batch_due_second is not null))
    or exists(select 1 from public.tt_results where session_id=s) then raise exception 'Initial session only'; end if;
  if has_function_privilege('anon','public.tt_engine_snapshot(uuid)','execute')
    or has_function_privilege('anon','public.tt_engine_control(uuid,uuid,text)','execute')
    or has_function_privilege('authenticated','tt_private.engine_advance(uuid,timestamptz,integer)','execute')
    or has_function_privilege('authenticated','tt_private.engine_company_tick(uuid,uuid,integer)','execute')
    or has_function_privilege('authenticated','tt_private.engine_post(uuid,uuid,integer,text,text,bigint,bigint,bigint,text)','execute')
    or has_function_privilege('authenticated','tt_private.engine_cron()','execute')
    or has_table_privilege('authenticated','public.tt_companies','UPDATE') then
    raise exception 'FAIL: unexpected browser write or function access';
  end if;
  select user_id into strict a from public.tt_memberships where session_id=s and role='admin';
  select m.user_id into strict u from public.tt_memberships m join public.tt_companies c on c.id=m.company_id
    where m.session_id=s and c.slot=1;
  perform set_config('tt.test.session',s::text,true);
  perform set_config('tt.test.admin',a::text,true);
  perform set_config('tt.test.team',u::text,true);
end $$;

set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team'),true),
       set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; j jsonb;
begin
  j:=public.tt_engine_snapshot(s);
  if jsonb_array_length(j->'companies')<>1 or (j->'companies'->0->>'slot')::int<>1
      or jsonb_array_length(j->'inventory')<>5 or jsonb_array_length(j->'lines')<>2 then
    raise exception 'FAIL: team snapshot isolation';
  end if;
  begin
    perform public.tt_engine_control(s,gen_random_uuid(),'start');
    raise exception 'FAIL: team started game';
  exception when insufficient_privilege then null;
  end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.admin'),true),
       set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.admin'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  if jsonb_array_length(public.tt_engine_snapshot(s)->'companies')<>15 then raise exception 'FAIL: admin snapshot'; end if;
  begin
    perform public.tt_engine_control(s,gen_random_uuid(),'start');
    raise exception 'FAIL: started without company names';
  exception when raise_exception then
    if sqlerrm<>'All 15 companies must be registered' then raise; end if;
  end;
end $$;
reset role;
update public.tt_companies set name='Engine Test '||slot
where session_id=current_setting('tt.test.session')::uuid;

set local role authenticated;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; req uuid:=gen_random_uuid();
begin
  if public.tt_engine_control(s,req,'start')<>'running' then raise exception 'FAIL: admin start'; end if;
  if public.tt_engine_control(s,req,'start')<>'running' then raise exception 'FAIL: start retry'; end if;
end $$;
reset role;

-- Two equally configured companies must have identical cash and profit.
update public.tt_production_lines l set enabled=true,product_id='earbuds'
where l.session_id=current_setting('tt.test.session')::uuid and l.line_no=1
  and exists(select 1 from public.tt_companies c where c.id=l.company_id and c.slot in (1,2));
-- Locked product on a third company must never manufacture.
update public.tt_production_lines l set enabled=true,product_id='laptop'
where l.session_id=current_setting('tt.test.session')::uuid and l.line_no=1
  and exists(select 1 from public.tt_companies c where c.id=l.company_id and c.slot=3);
-- Fixture: insufficient money to produce a single unit, no negative cash.
update public.tt_companies set cash_paise=1000 where session_id=current_setting('tt.test.session')::uuid and slot=4;
update public.tt_production_lines l set enabled=true,product_id='earbuds'
where l.session_id=current_setting('tt.test.session')::uuid and l.line_no=1
  and exists(select 1 from public.tt_companies c where c.id=l.company_id and c.slot=4);
-- Fixture: warehouse target shared by two simultaneous lines.
update public.tt_production_lines l set enabled=true,product_id='earbuds',inventory_target=70
where l.session_id=current_setting('tt.test.session')::uuid
  and exists(select 1 from public.tt_companies c where c.id=l.company_id and c.slot=5);

-- Fixture: complete a scheduled level upgrade (actual purchase validation is Module 6).
insert into public.tt_upgrades(session_id,company_id,kind,from_level,to_level,cost_paise,start_second,due_second)
select session_id,id,'company',1,2,0,0,30 from public.tt_companies
where session_id=current_setting('tt.test.session')::uuid and slot=6;
-- Budget and premium pricing fixtures.
update public.tt_inventory i set pricing_strategy=case c.slot when 7 then 'budget' else 'premium' end
from public.tt_companies c where c.id=i.company_id and c.slot in (7,8)
  and i.session_id=current_setting('tt.test.session')::uuid and i.product_id='earbuds';
update public.tt_production_lines l set enabled=true,product_id='earbuds'
where l.session_id=current_setting('tt.test.session')::uuid and l.line_no=1
  and exists(select 1 from public.tt_companies c where c.id=l.company_id and c.slot in(7,8));
-- Aggressive production: must respect shared warehouse even with high targets and machinery.
update public.tt_production_lines l set enabled=true,product_id='earbuds',inventory_target=1000,machine_level=3
where l.session_id=current_setting('tt.test.session')::uuid
  and exists(select 1 from public.tt_companies c where c.id=l.company_id and c.slot=9);
update public.tt_workstations w set level=3 where w.session_id=current_setting('tt.test.session')::uuid
  and w.department='production' and exists(select 1 from public.tt_companies c where c.id=w.company_id and c.slot=9);

-- Use fixed synthetic time only through the private function; not exposed to browser.
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; a timestamptz; c uuid; c5 uuid; ledger_count bigint;
begin
  select clock_anchor_at into strict a from public.tt_sessions where id=s;
  select id into strict c from public.tt_companies where session_id=s and slot=1;
  select id into strict c5 from public.tt_companies where session_id=s and slot=5;
  if tt_private.engine_advance(s,a+interval '29 seconds',20)<>0 then raise exception 'FAIL: early tick'; end if;
  if tt_private.engine_advance(s,a+interval '30 seconds',20)<>1 then raise exception 'FAIL: tick one'; end if;
  if (select cash_paise from public.tt_companies where id=c)<>96400000
     or (select cumulative_profit_paise from public.tt_companies where id=c)<>0
     or (select batch_quantity from public.tt_production_lines where company_id=c and line_no=1)<>60 then
    raise exception 'FAIL: prepaid batch accounting';
  end if;
  if (select sum(batch_quantity) from public.tt_production_lines where company_id=c5)<>70 then
    raise exception 'FAIL: target reservation across two lines';
  end if;
  if exists(select 1 from public.tt_production_lines l join public.tt_companies x on x.id=l.company_id
    where l.session_id=s and x.slot in(3,4) and l.batch_due_second is not null) then
    raise exception 'FAIL: locked product or insufficient cash manufactured';
  end if;
  if tt_private.engine_advance(s,a+interval '60 seconds',20)<>2 then raise exception 'FAIL: tick two'; end if;
  if (select cash_paise from public.tt_companies where id=c)<>95800000
     or (select cumulative_revenue_paise from public.tt_companies where id=c)<>3000000
     or (select cumulative_expense_paise from public.tt_companies where id=c)<>1800000
     or (select cumulative_profit_paise from public.tt_companies where id=c)<>1200000
     or (select quantity from public.tt_inventory where company_id=c and product_id='earbuds')<>30
     or (select cost_basis_paise from public.tt_inventory where company_id=c and product_id='earbuds')<>1800000 then
    raise exception 'FAIL: completed batch, sale, COGS or inventory accounting';
  end if;
  if (select level from public.tt_companies where session_id=s and slot=6)<>2
     or (select count(*) from public.tt_production_lines l join public.tt_companies x on x.id=l.company_id
         where l.session_id=s and x.slot=6)<>3 then raise exception 'FAIL: company expansion completion'; end if;
  if (select cumulative_revenue_paise from public.tt_companies where session_id=s and slot=7)<>3510000
     or (select cumulative_revenue_paise from public.tt_companies where session_id=s and slot=8)<>2415000 then
    raise exception 'FAIL: budget/premium pricing';
  end if;
  if (select sum(i.quantity) from public.tt_inventory i join public.tt_companies x on x.id=i.company_id
      where i.session_id=s and x.slot=9)
    +(select coalesce(sum(l.batch_quantity),0) from public.tt_production_lines l join public.tt_companies x on x.id=l.company_id
      where l.session_id=s and x.slot=9)>300 then raise exception 'FAIL: warehouse reservation'; end if;
  select count(*) into ledger_count from public.tt_transactions where session_id=s;
  perform tt_private.engine_advance(s,a+interval '60 seconds',20);
  if (select count(*) from public.tt_transactions where session_id=s)<>ledger_count then
    raise exception 'FAIL: duplicate tick changed ledger';
  end if;
  if tt_private.engine_advance(s,a+interval '300 seconds',20)<>10 then raise exception 'FAIL: catch-up'; end if;
  if (select count(*) from public.tt_transactions where session_id=s and company_id=c and kind='monthly_operations')<>1
     or (select operating_arrears_paise from public.tt_companies where session_id=s and slot=4)<>4499000
     or (select cumulative_profit_paise from public.tt_companies where session_id=s and slot=4)<>-4500000 then
    raise exception 'FAIL: month bill or insolvency accrual';
  end if;
  if (select count(distinct cash_paise) from public.tt_companies where session_id=s and slot in(1,2))<>1
     or (select count(distinct cumulative_profit_paise) from public.tt_companies where session_id=s and slot in(1,2))<>1 then
    raise exception 'FAIL: equal companies diverged';
  end if;
  -- Rebase the already tested tick 10 to the live clock before testing admin pause.
  update public.tt_sessions set elapsed_at_anchor_seconds=300,clock_anchor_at=clock_timestamp() where id=s;
end $$;
set local role authenticated;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; e int;
begin
  if public.tt_engine_control(s,gen_random_uuid(),'pause')<>'paused' then raise exception 'FAIL: admin pause'; end if;
  e:=(public.tt_engine_snapshot(s)->>'elapsed')::int;
  if e<300 or e>=330 then raise exception 'FAIL: pause anchor'; end if;
end $$;
reset role;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; v public.tt_sessions%rowtype;
begin
  select * into strict v from public.tt_sessions where id=s;
  if tt_private.engine_elapsed(v,clock_timestamp()+interval '5 minutes')<>v.elapsed_at_anchor_seconds
      or tt_private.engine_advance(s,clock_timestamp()+interval '5 minutes',20)<>10 then
    raise exception 'FAIL: paused clock or economic ticks advanced';
  end if;
end $$;
set local role authenticated;
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  if public.tt_engine_control(s,gen_random_uuid(),'resume')<>'running' then raise exception 'FAIL: resume'; end if;
end $$;
reset role;

-- Finish the whole 90-minute simulation in bounded catch-up chunks.
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; n int; c uuid; t timestamptz:=clock_timestamp()+interval '90 minutes';
begin
  for n in 1..9 loop
    perform tt_private.engine_advance(s,t,20);
  end loop;
  if not exists(select 1 from public.tt_sessions where id=s and status='finished'
      and processed_tick=180 and elapsed_at_anchor_seconds=5400) then raise exception 'FAIL: finish at tick 180'; end if;
  if (select count(*) from tt_private.tick_runs where session_id=s)<>180
     or exists(select 1 from public.tt_production_lines where session_id=s and batch_due_second is not null)
     or exists(select 1 from public.tt_results where session_id=s) then raise exception 'FAIL: final tick, batches or premature results'; end if;
  if exists(select 1 from public.tt_companies x join public.tt_levels lv on lv.level=x.level where x.session_id=s
    and (select sum(i.quantity) from public.tt_inventory i where i.company_id=x.id)>lv.warehouse_capacity) then
    raise exception 'FAIL: final warehouse capacity';
  end if;
  if exists(select 1 from public.tt_companies x where x.session_id=s and
    (x.cumulative_profit_paise<>x.cumulative_revenue_paise-x.cumulative_expense_paise or x.cash_paise<0
      or x.efficiency_bp not between 0 and 10000 or x.satisfaction not between 0 and 100)) then
    raise exception 'FAIL: final financial or metrics invariant';
  end if;
  -- Ignore the intentionally underfunded fixture's artificial opening balance only.
  if exists(select 1 from public.tt_companies x where x.session_id=s and x.slot<>4 and
    (x.cash_paise<>(select sum(cash_delta_paise) from public.tt_transactions t where t.company_id=x.id)
     or x.cumulative_profit_paise<>(select sum(profit_delta_paise) from public.tt_transactions t where t.company_id=x.id))) then
    raise exception 'FAIL: full ledger reconciliation';
  end if;
  select id into strict c from public.tt_companies where session_id=s and slot=1;
  if (select count(*) from public.tt_transactions where company_id=c and kind='monthly_operations')<>18 then
    raise exception 'FAIL: expected 18 months';
  end if;
  if tt_private.engine_advance(s,t+interval '1 hour',20)<>180 then raise exception 'FAIL: post-finish advancement'; end if;
end $$;
rollback;
select 'PASS: engine isolation, role checks, start guard, batch/sales/ledger, targets, insolvency, equal teams, retry, pause/resume, 180 ticks and 18 months; fixtures rolled back' as result;
