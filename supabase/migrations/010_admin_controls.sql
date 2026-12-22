-- Schema 10: official competition controls, per-session duration and optional extra teams.
begin;
do $$
begin
  if public.tt_schema_version()<>9 then raise exception 'Schema 9 required'; end if;
  if tt_private.rehearsal_cron_active() then raise exception 'Deactivate engine Cron first'; end if;
  if not exists(select 1 from public.tt_sessions where status='waiting' and processed_tick=0 and elapsed_at_anchor_seconds=0)
    or exists(select 1 from public.tt_sessions where status in ('running','paused','market_event')) then
    raise exception 'Fresh waiting competition required';
  end if;
end $$;
alter table public.tt_sessions add column duration_seconds integer not null default 5400
  check(duration_seconds between 900 and 7200 and duration_seconds%300=0);
-- Preserve historical durations (90 minutes); allow new per-session maximums.
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_sessions'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%elapsed_at_anchor_seconds%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table public.tt_sessions drop constraint %I',n);
end $$;
alter table public.tt_sessions add constraint m12_elapsed_at_anchor_seconds_bounds check (elapsed_at_anchor_seconds between 0 and 7200);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_sessions'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%processed_tick%' and pg_get_constraintdef(oid) like '%180%';
  execute format('alter table public.tt_sessions drop constraint %I',n);
end $$;
alter table public.tt_sessions add constraint m12_processed_tick_bounds check (processed_tick between 0 and 240);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_companies'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%slot%' and pg_get_constraintdef(oid) like '%15%';
  execute format('alter table public.tt_companies drop constraint %I',n);
end $$;
alter table public.tt_companies add constraint m12_slot_bounds check (slot between 1 and 17);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_upgrades'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%start_second%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table public.tt_upgrades drop constraint %I',n);
end $$;
alter table public.tt_upgrades add constraint m12_start_second_bounds check (start_second between 0 and 7200);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='tt_private.npc_schedule'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%due_second%' and pg_get_constraintdef(oid) not like '%dispatched_second%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table tt_private.npc_schedule drop constraint %I',n);
end $$;
alter table tt_private.npc_schedule add constraint m12_due_second_bounds check (due_second between 0 and 7200);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='tt_private.npc_schedule'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%dispatched_second%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table tt_private.npc_schedule drop constraint %I',n);
end $$;
alter table tt_private.npc_schedule add constraint m12_dispatched_second_bounds check (dispatched_second between due_second and 7200);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_opportunities'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%offered_second%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table public.tt_opportunities drop constraint %I',n);
end $$;
alter table public.tt_opportunities add constraint m12_offered_second_bounds check (offered_second between 0 and 7200);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_marketing'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%start_second%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table public.tt_marketing drop constraint %I',n);
end $$;
alter table public.tt_marketing add constraint m12_start_second_bounds check (start_second between 0 and 7200);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_research'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%completed_second%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table public.tt_research drop constraint %I',n);
end $$;
alter table public.tt_research add constraint m12_completed_second_bounds check (completed_second between 0 and 7200);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_transactions'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%simulation_second%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table public.tt_transactions drop constraint %I',n);
end $$;
alter table public.tt_transactions add constraint m12_simulation_second_bounds check (simulation_second between 0 and 7200);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_market_events'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%start_second%' and pg_get_constraintdef(oid) like '%5340%';
  execute format('alter table public.tt_market_events drop constraint %I',n);
end $$;
alter table public.tt_market_events add constraint m12_start_second_bounds check (start_second between 0 and 7140);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_market_decisions'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%submitted_second%' and pg_get_constraintdef(oid) not like '%resolved_second%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table public.tt_market_decisions drop constraint %I',n);
end $$;
alter table public.tt_market_decisions add constraint m12_submitted_second_bounds check (submitted_second between 0 and 7200);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_market_decisions'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%resolved_second%' and pg_get_constraintdef(oid) like '%5400%';
  execute format('alter table public.tt_market_decisions drop constraint %I',n);
end $$;
alter table public.tt_market_decisions add constraint m12_resolved_second_bounds check (resolved_second between 0 and 7200 and resolved_second>=submitted_second);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='public.tt_results'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%rank%' and pg_get_constraintdef(oid) like '%15%';
  execute format('alter table public.tt_results drop constraint %I',n);
end $$;
alter table public.tt_results add constraint m12_rank_bounds check (rank between 1 and 17);
do $$ declare n text; begin
  select conname into strict n from pg_constraint
    where conrelid='tt_private.tick_runs'::regclass and contype='c'
      and pg_get_constraintdef(oid) like '%tick_no%' and pg_get_constraintdef(oid) like '%180%';
  execute format('alter table tt_private.tick_runs drop constraint %I',n);
end $$;
alter table tt_private.tick_runs add constraint m12_tick_no_bounds check (tick_no between 1 and 240);
alter table public.tt_sessions add constraint m12_session_clock_bounds
  check(elapsed_at_anchor_seconds<=duration_seconds and processed_tick<=duration_seconds/30);

-- Equal initial state for added slots. No email/password creation from the browser.
create function tt_private.initialize_team(p_session uuid,p_user uuid,p_slot integer)
returns uuid language plpgsql set search_path='' as $$
declare v_session uuid:=p_session; v_slot integer:=p_slot; v_company uuid;
  v_rules public.tt_rules%rowtype; v_level public.tt_levels%rowtype;
begin
  select * into strict v_rules from public.tt_rules where singleton;
  select * into strict v_level from public.tt_levels where level=1;
    insert into public.tt_companies(session_id,slot,name,level,cash_paise,satisfaction)
      values(v_session,v_slot,null,1,v_rules.starting_cash_paise,v_rules.starting_satisfaction) returning id into v_company;
    insert into public.tt_memberships(session_id,user_id,role,company_id)
      values(v_session,p_user,'team',v_company);
    insert into public.tt_inventory(session_id,company_id,product_id) select v_session,v_company,p.id from public.tt_products p;
    insert into public.tt_workforce(session_id,company_id,department,employee_count) values
      (v_session,v_company,'production',v_rules.starting_production),
      (v_session,v_company,'sales',v_rules.starting_sales),
      (v_session,v_company,'operations',v_rules.starting_operations);
    insert into public.tt_workstations(session_id,company_id,department) values
      (v_session,v_company,'production'),(v_session,v_company,'sales'),(v_session,v_company,'operations');
    insert into public.tt_production_lines(session_id,company_id,line_no)
      select v_session,v_company,n from generate_series(1,v_level.production_lines::integer) as g(n);
    insert into public.tt_transactions(session_id,company_id,kind,cash_delta_paise,profit_delta_paise,
      balance_after_paise,simulation_second,idempotency_key,description)
      values(v_session,v_company,'opening_capital',v_rules.starting_cash_paise,0,
        v_rules.starting_cash_paise,0,'opening-capital','Initial virtual capital');
  return v_company;
end $$;
revoke all on function tt_private.initialize_team(uuid,uuid,integer) from public,anon,authenticated;
create or replace function tt_private.create_waiting_session(
  p_admin uuid, p_teams uuid[], p_name text, p_parent uuid
) returns uuid language plpgsql set search_path='' as $$
declare
  v_session uuid;
  v_company uuid;
  v_slot integer;
  v_rules public.tt_rules%rowtype;
  v_level public.tt_levels%rowtype;
begin
  if p_admin is null or coalesce(cardinality(p_teams),0) not between 15 and 17
    or exists(select 1 from unnest(p_teams) as u(id) where u.id is null or u.id=p_admin)
    or (select count(distinct u.id) from unnest(p_teams) as u(id))<>cardinality(p_teams) then
    raise exception '15–17 distinct teams and one admin required';
  end if;
  if (select count(*) from auth.users u where u.id=any(array_prepend(p_admin,p_teams))
      and u.email_confirmed_at is not null and u.deleted_at is null and not coalesce(u.is_anonymous,false))<>cardinality(p_teams)+1 then
    raise exception 'All assigned Auth accounts must exist and be confirmed';
  end if;
  if exists(select 1 from public.tt_sessions s where s.status in ('waiting','running','paused','market_event')) then
    raise exception 'A live competition already exists';
  end if;
  select * into strict v_rules from public.tt_rules r where r.singleton;
  select * into strict v_level from public.tt_levels l where l.level=1;
  insert into public.tt_sessions(name,reset_from_session_id) values(p_name,p_parent) returning id into v_session;
  insert into public.tt_memberships(session_id,user_id,role,company_id) values(v_session,p_admin,'admin',null);
  for v_slot in 1..cardinality(p_teams) loop
    perform tt_private.initialize_team(v_session,p_teams[v_slot],v_slot);
  end loop;
  return v_session;
end $$;
create or replace function public.tt_reset_competition(p_session_id uuid)
returns uuid language plpgsql security definer set search_path='' as $$
declare
  v_status text;
  v_child uuid;
  v_teams uuid[];
  v_admin uuid := auth.uid();
  v_latest uuid;
begin
  if v_admin is null or not tt_private.is_admin(p_session_id) then
    raise exception 'Administrator membership required' using errcode='42501';
  end if;
  perform pg_advisory_xact_lock(704001);
  select s.status into v_status from public.tt_sessions s where s.id=p_session_id for update;
  if v_status is distinct from 'results_published' then raise exception 'Publish final results before resetting'; end if;
  select s.id into v_child from public.tt_sessions s where s.reset_from_session_id=p_session_id;
  if v_child is not null then return v_child; end if;
  select s.id into v_latest from public.tt_sessions s order by s.created_at desc,s.id desc limit 1;
  if v_latest is distinct from p_session_id then raise exception 'Only the latest completed competition can be reset'; end if;
  if (select count(*) from public.tt_results r where r.session_id=p_session_id)<>(select count(*) from public.tt_companies where session_id=p_session_id) then
    raise exception 'All final results must be present';
  end if;
  if exists(select 1 from public.tt_market_events e where e.session_id=p_session_id and e.status='open') then
    raise exception 'Open market event must be resolved before reset';
  end if;
  select array_agg(m.user_id order by c.slot) into v_teams
    from public.tt_memberships m join public.tt_companies c
      on c.id=m.company_id and c.session_id=m.session_id
    where m.session_id=p_session_id and m.role='team';
  v_child:=tt_private.create_waiting_session(v_admin,v_teams,'Tech Tycoon - New Competition',p_session_id);
  insert into tt_private.admin_audit(session_id,actor_id,request_id,action_name,details)
    values(p_session_id,v_admin,gen_random_uuid(),'reset_competition',jsonb_build_object('new_session_id',v_child));
  return v_child;
end $$;
create or replace function tt_private.engine_elapsed(p_session public.tt_sessions,p_now timestamptz)
returns integer language sql stable set search_path='' as $$
  select least(($1).duration_seconds,greatest(0,($1).elapsed_at_anchor_seconds+
    case when ($1).status in ('running','market_event')
      then greatest(0, floor(extract(epoch from ($2-($1).clock_anchor_at)))::integer)
      else 0 end));
$$;
create or replace function tt_private.engine_company_tick(p_session uuid,p_company uuid,p_tick integer)
returns void language plpgsql set search_path='' as $$
declare
  r public.tt_rules%rowtype;
  c public.tt_companies%rowtype;
  lv public.tt_levels%rowtype;
  ln public.tt_production_lines%rowtype;
  up public.tt_upgrades%rowtype;
  pr public.tt_products%rowtype;
  iv record;
  sec integer:=p_tick*30;
  prefix text:='tick:'||p_tick::text||':';
  prod integer; sales integer; ops integer; staff integer;
  prod_ws integer; sales_ws integer; ops_ws integer;
  capacity_lines integer; busy_lines integer;
  occupied integer; reserved_product integer;
  batch integer; duration integer; unit_cost bigint; batch_cost bigint;
  demand integer; sold integer; price bigint; revenue bigint; cogs bigint;
  demand_total integer:=0; sold_total integer:=0;
  research_demand integer; marketing_demand integer;
  bill bigint; pay bigint; available bigint; arrears bigint;
  tick_eff integer; sat_delta integer:=0; month_demand bigint; month_sold bigint;
begin
  select * into strict r from public.tt_rules where singleton;
  r.duration_seconds:=(select duration_seconds from public.tt_sessions where id=p_session);
  select * into strict c from public.tt_companies where session_id=p_session and id=p_company for update;

  for up in select * from public.tt_upgrades where session_id=p_session and company_id=p_company
      and status='pending' and due_second<=sec order by due_second,id loop
    if up.kind='company' then
      update public.tt_companies set level=up.to_level where id=p_company and level=up.from_level;
      if not found then raise exception 'Invalid company upgrade'; end if;
      insert into public.tt_production_lines(session_id,company_id,line_no)
        select p_session,p_company,n from public.tt_levels l
          cross join lateral generate_series(1,l.production_lines::integer) g(n)
        where l.level=up.to_level on conflict do nothing;
    elsif up.kind='machine' then
      update public.tt_production_lines set machine_level=up.to_level
       where session_id=p_session and company_id=p_company and line_no=up.line_no and machine_level=up.from_level;
      if not found then raise exception 'Invalid machine upgrade'; end if;
    else
      update public.tt_workstations set level=up.to_level
       where session_id=p_session and company_id=p_company and department=up.department and level=up.from_level;
      if not found then raise exception 'Invalid workstation upgrade'; end if;
    end if;
    update public.tt_upgrades set status='completed' where id=up.id;
  end loop;
  select * into strict c from public.tt_companies where id=p_company;
  select * into strict lv from public.tt_levels where level=c.level;
  select coalesce(max(employee_count) filter(where department='production'),0),
         coalesce(max(employee_count) filter(where department='sales'),0),
         coalesce(max(employee_count) filter(where department='operations'),0),
         coalesce(sum(employee_count),0)
    into prod,sales,ops,staff from public.tt_workforce where session_id=p_session and company_id=p_company;
  select coalesce(max(level) filter(where department='production'),1),
         coalesce(max(level) filter(where department='sales'),1),
         coalesce(max(level) filter(where department='operations'),1)
    into prod_ws,sales_ws,ops_ws from public.tt_workstations where session_id=p_session and company_id=p_company;
  capacity_lines:=least(lv.production_lines,case when prod=0 then 0 else greatest(1,prod*2/5) end);

  -- Previously paid work in progress becomes inventory exactly once.
  for ln in select * from public.tt_production_lines where session_id=p_session and company_id=p_company
      and batch_due_second<=sec order by line_no loop
    update public.tt_inventory set quantity=quantity+ln.batch_quantity,
      cost_basis_paise=cost_basis_paise+ln.batch_cost_paise
      where session_id=p_session and company_id=p_company and product_id=ln.batch_product_id;
    if not found then raise exception 'Missing inventory row'; end if;
    update public.tt_production_lines set batch_product_id=null,batch_quantity=null,batch_cost_paise=null,batch_due_second=null
      where session_id=p_session and company_id=p_company and line_no=ln.line_no;
  end loop;

  -- Demand exists for products currently stocked or offered by an enabled line.
  -- Sales headcount limits demand fulfillment, not the underlying customer demand.
  for iv in select i.*,p.price_paise,p.demand_per_tick,pp.price_percent,pp.demand_percent
    from public.tt_inventory i join public.tt_products p on p.id=i.product_id
    join public.tt_pricing pp on pp.strategy=i.pricing_strategy
    where i.session_id=p_session and i.company_id=p_company and p.unlock_level<=c.level
      and (i.quantity>0 or exists(select 1 from public.tt_production_lines l
       where l.session_id=p_session and l.company_id=p_company and l.enabled and l.product_id=i.product_id))
    order by i.product_id loop
    research_demand:=case when exists(select 1 from public.tt_research x
      where x.session_id=p_session and x.company_id=p_company and x.product_id=iv.product_id
        and x.research_type='product_innovation' and x.completed_second<=sec) then r.research_demand_percent else 100 end;
    select coalesce(max(demand_percent),100) into marketing_demand from public.tt_marketing
      where session_id=p_session and company_id=p_company and product_id=iv.product_id
        and start_second<=sec and end_second>sec;
    demand:=greatest(1,(iv.demand_per_tick::bigint*iv.demand_percent*research_demand*marketing_demand*greatest(300,sales*(100+20*(sales_ws-1)))/300000000)::integer);
    sold:=least(iv.quantity,demand,(demand::bigint*sales*(100+20*(sales_ws-1))/300)::integer);
    demand_total:=demand_total+demand; sold_total:=sold_total+sold;
    if sold>0 then
      price:=iv.price_paise*iv.price_percent/100;
      revenue:=price*sold;
      cogs:=case when sold=iv.quantity then iv.cost_basis_paise else iv.cost_basis_paise*sold/iv.quantity end;
      update public.tt_inventory set quantity=quantity-sold,cost_basis_paise=cost_basis_paise-cogs,
        units_sold=units_sold+sold
        where session_id=p_session and company_id=p_company and product_id=iv.product_id;
      perform tt_private.engine_post(p_session,p_company,sec,prefix||'sale:'||iv.product_id,
        'sale',revenue,revenue,cogs,'Automatic sale; cost of goods recognized');
    end if;
  end loop;

  -- Full salary/overhead expense accrues even if insolvent. Unpaid part is a liability.
  -- No negative cash, no free labor; arrears are serviced before new manufacturing.
  if sec%r.month_seconds=0 then
    bill:=staff*r.salary_per_employee_paise+lv.monthly_overhead_paise*(100-5*(ops_ws-1))/100;
    select cash_paise into strict available from public.tt_companies where id=p_company;
    pay:=least(available,bill);
    perform tt_private.engine_post(p_session,p_company,sec,prefix||'month-bill','monthly_operations',-pay,0,bill,
      'Monthly salaries and overhead (unpaid amount becomes arrears)');
    update public.tt_companies set operating_arrears_paise=operating_arrears_paise+bill-pay where id=p_company;
  end if;
  select cash_paise,operating_arrears_paise into strict available,arrears from public.tt_companies where id=p_company;
  pay:=least(available,arrears);
  if pay>0 then
    perform tt_private.engine_post(p_session,p_company,sec,prefix||'arrears','arrears_payment',-pay,0,0,'Pay accrued operating debt');
    update public.tt_companies set operating_arrears_paise=operating_arrears_paise-pay where id=p_company;
  end if;

  select count(*) into busy_lines from public.tt_production_lines
    where session_id=p_session and company_id=p_company and batch_due_second is not null;
  -- Reservations count BOTH physical inventory and prepaid unfinished batches.
  select (select coalesce(sum(quantity),0) from public.tt_inventory where session_id=p_session and company_id=p_company)
       + (select coalesce(sum(batch_quantity),0) from public.tt_production_lines where session_id=p_session and company_id=p_company)
    into occupied;
  for ln in select * from public.tt_production_lines where session_id=p_session and company_id=p_company
      and enabled and batch_due_second is null order by line_no loop
    exit when busy_lines>=capacity_lines or sec>=r.duration_seconds;
    if exists(select 1 from public.tt_upgrades u where u.session_id=p_session and u.company_id=p_company
      and u.kind='machine' and u.line_no=ln.line_no and u.status='pending') then continue; end if;
    select * into strict pr from public.tt_products where id=ln.product_id;
    if pr.unlock_level>c.level then continue; end if;
    select quantity+(select coalesce(sum(batch_quantity),0) from public.tt_production_lines
      where session_id=p_session and company_id=p_company and batch_product_id=pr.id)
      into strict reserved_product from public.tt_inventory where session_id=p_session and company_id=p_company and product_id=pr.id;
    -- Upgrades increase batch capacity by 20% per level, not speed.
    batch:=pr.batch*(100+20*(ln.machine_level-1)+20*(prod_ws-1))/100;
    if exists(select 1 from public.tt_research where session_id=p_session and company_id=p_company
      and product_id=pr.id and research_type='production_automation' and completed_second<=sec) then
      batch:=batch*r.research_batch_percent/100;
    end if;
    batch:=least(batch,ln.inventory_target-reserved_product,lv.warehouse_capacity-occupied);
    if batch<=0 then continue; end if;
    duration:=((pr.duration_seconds+r.tick_seconds-1)/r.tick_seconds)*r.tick_seconds;
    if sec+duration>r.duration_seconds then continue; end if;
    unit_cost:=pr.cost_paise;
    if exists(select 1 from public.tt_research where session_id=p_session and company_id=p_company
      and product_id=pr.id and research_type='manufacturing_optimization' and completed_second<=sec) then
      unit_cost:=unit_cost*r.research_cost_percent/100;
    end if;
    select cash_paise,operating_arrears_paise into strict available,arrears from public.tt_companies where id=p_company;
    if arrears>0 then continue; end if;
    batch:=least(batch,least(1000,available/unit_cost)::integer);
    if batch<=0 then continue; end if;
    batch_cost:=unit_cost*batch;
    perform tt_private.engine_post(p_session,p_company,sec,prefix||'batch:'||ln.line_no,
      'batch_purchase',-batch_cost,0,0,'Prepaid manufacturing; cost held in work in progress');
    update public.tt_production_lines set batch_product_id=pr.id,batch_quantity=batch,batch_cost_paise=batch_cost,
      batch_due_second=sec+duration where session_id=p_session and company_id=p_company and line_no=ln.line_no;
    occupied:=occupied+batch; busy_lines:=busy_lines+1;
  end loop;

  -- Bounded cumulative efficiency: half fulfillment, half actual machine utilization.
  -- Monthly satisfaction: fulfillment bands; operations staffing can improve poor service by 1 point.
  tick_eff:=least(10000,5000*busy_lines/lv.production_lines+
    case when demand_total=0 then 0 else 5000*sold_total/demand_total end);
  month_demand:=c.month_demand_units+demand_total; month_sold:=c.month_sold_units+sold_total;
  if sec%r.month_seconds=0 then
    sat_delta:=case when month_demand=0 then -2 when month_sold*100>=month_demand*90 then 3
      when month_sold*100>=month_demand*70 then 1 when month_sold*100>=month_demand*40 then -1 else -3 end;
    if sat_delta<0 and month_demand>0 and ops*(100+20*(ops_ws-1))>=300 then sat_delta:=sat_delta+1; end if;
    month_demand:=0; month_sold:=0;
  end if;
  update public.tt_companies set
    month_demand_units=month_demand,month_sold_units=month_sold,
    satisfaction=greatest(0,least(100,satisfaction+sat_delta)),
    efficiency_sum_bp=efficiency_sum_bp+tick_eff,
    efficiency_bp=((efficiency_sum_bp+tick_eff)/p_tick)::integer,
    state_version=state_version+1,updated_at=clock_timestamp()
    where id=p_company;
end $$;
create or replace function tt_private.npc_enqueue(p_session uuid,p_sequence integer,p_after integer)
returns void language plpgsql set search_path='' as $$
declare r public.tt_rules%rowtype; due integer; k text; rt text; products text[];
begin
  select * into strict r from public.tt_rules where singleton;
  r.duration_seconds:=(select duration_seconds from public.tt_sessions where id=p_session);
  due:=p_after+(r.npc_interval_min_seconds/r.tick_seconds+
    floor(random()*(1+(r.npc_interval_max_seconds-r.npc_interval_min_seconds)/r.tick_seconds))::integer)*r.tick_seconds;
  if due+r.npc_offer_seconds>r.duration_seconds then return; end if;
  k:=case when random()<0.5 then 'marketing' else 'research' end;
  if k='research' then
    rt:=(array['manufacturing_optimization','product_innovation','production_automation'])[1+floor(random()*3)::integer];
  end if;
  select array_agg(id order by random()) into products from public.tt_products;
  insert into tt_private.npc_schedule(session_id,sequence_no,due_second,kind,research_type,product_order)
    values(p_session,p_sequence,due,k,rt,products);
end $$;
create or replace function tt_private.npc_tick(p_session uuid,p_second integer,p_dispatch boolean)
returns void language plpgsql set search_path='' as $$
declare r public.tt_rules%rowtype; q tt_private.npc_schedule%rowtype;
begin
  update public.tt_opportunities set status='expired'
    where session_id=p_session and status='offered' and expires_second<=p_second;
  if not p_dispatch then return; end if;
  select * into strict r from public.tt_rules where singleton;
  r.duration_seconds:=(select duration_seconds from public.tt_sessions where id=p_session);
  if not exists(select 1 from tt_private.npc_schedule where session_id=p_session) then
    perform tt_private.npc_enqueue(p_session,1,0);
  end if;
  select * into q from tt_private.npc_schedule
    where session_id=p_session and dispatched_second is null order by sequence_no limit 1;
  if not found or q.due_second>p_second then return; end if;
  update tt_private.npc_schedule set dispatched_second=p_second where id=q.id;
  if p_second+r.npc_offer_seconds<=r.duration_seconds then
    insert into public.tt_opportunities(session_id,company_id,schedule_id,product_id,kind,research_type,cost_paise,offered_second,expires_second)
    select p_session,c.id,q.id,p.id,q.kind,q.research_type,
      case q.kind when 'marketing' then p.marketing_cost_paise else p.research_cost_paise end,
      p_second,p_second+r.npc_offer_seconds
    from public.tt_companies c
    cross join lateral (
      select pr.* from unnest(q.product_order) with ordinality as o(product_id,ord)
      join public.tt_products pr on pr.id=o.product_id
      where pr.unlock_level<=c.level
        and (q.kind='marketing' or not exists(
          select 1 from public.tt_research x where x.session_id=p_session and x.company_id=c.id
            and x.product_id=pr.id and x.research_type=q.research_type))
      order by o.ord limit 1
    ) p
    where c.session_id=p_session and c.name is not null
      and not exists(select 1 from public.tt_opportunities x where x.session_id=p_session and x.company_id=c.id and x.status='offered');
  end if;
  perform tt_private.npc_enqueue(p_session,q.sequence_no+1,p_second);
end $$;
create or replace function public.tt_business_action(p_session_id uuid,p_request_id uuid,p_action text,p_body jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  m public.tt_memberships%rowtype; s public.tt_sessions%rowtype;
  c public.tt_companies%rowtype; r public.tt_rules%rowtype; lv public.tt_levels%rowtype;
  ln public.tt_production_lines%rowtype; p public.tt_products%rowtype;
  w public.tt_workstations%rowtype; loan public.tt_loans%rowtype;
  receipt tt_private.action_receipts%rowtype; offer public.tt_opportunities%rowtype; offer_id uuid;
  t timestamptz; elapsed integer; due integer; duration integer;
  line integer; target integer; quantity integer; staff integer; from_staff integer;
  department_name text; destination text; strategy_name text; product_name text;
  upgrade_kind text; current_level integer; expected_level integer;
  cost bigint:=0; key text; response jsonb;
begin
  select * into m from public.tt_memberships
    where session_id=p_session_id and user_id=auth.uid() and role='team';
  if not found then raise exception 'Team membership required' using errcode='42501'; end if;
  if p_request_id is null or p_action is null or jsonb_typeof(p_body) is distinct from 'object'
     or octet_length(p_body::text)>1024 then raise exception 'Invalid business request'; end if;
  select * into strict s from public.tt_sessions where id=p_session_id for update;
  select * into receipt from tt_private.action_receipts
    where session_id=s.id and company_id=m.company_id and request_id=p_request_id;
  if found then
    if receipt.action_name<>p_action or receipt.request_body<>p_body then raise exception 'Request ID already used'; end if;
    return receipt.response_body;
  end if;
  if s.status<>'running' then raise exception 'Business actions require a running competition'; end if;
  t:=clock_timestamp();
  elapsed:=tt_private.engine_elapsed(s,t);
  if elapsed>=s.duration_seconds then raise exception 'Competition time is over'; end if;
  if elapsed/30-s.processed_tick>20 then raise exception 'Engine catching up; wait and retry'; end if;
  perform tt_private.engine_advance(s.id,t,20);
  select * into strict c from public.tt_companies where session_id=s.id and id=m.company_id for update;
  if c.name is null then raise exception 'Company registration required'; end if;
  select * into strict r from public.tt_rules where singleton;
  r.duration_seconds:=s.duration_seconds;
  select * into strict lv from public.tt_levels where level=c.level;
  key:='action:'||p_request_id::text;

  if p_action in ('set_line','stop_line','upgrade_machine') then
    line:=tt_private.action_int(p_body,'line',1,4);
    select * into ln from public.tt_production_lines where session_id=s.id and company_id=c.id and line_no=line;
    if not found then raise exception 'Production line unavailable'; end if;
  end if;

  case p_action
    when 'accept_offer','decline_offer' then
      if jsonb_typeof(p_body->'offer') is distinct from 'string' then raise exception 'Invalid offer request'; end if;
      offer_id:=(p_body->>'offer')::uuid;
      if p_body<>jsonb_build_object('offer',offer_id) then raise exception 'Invalid offer request'; end if;
      select * into offer from public.tt_opportunities
        where id=offer_id and session_id=s.id and company_id=c.id and status='offered';
      if not found or elapsed>=offer.expires_second or elapsed<offer.offered_second then
        raise exception 'Offer is unavailable or expired';
      end if;
      if p_action='decline_offer' then
        update public.tt_opportunities set status='declined' where id=offer.id;
      else
        if c.operating_arrears_paise>0 then raise exception 'Clear unpaid operating bills first'; end if;
        if c.cash_paise<offer.cost_paise then raise exception 'Insufficient cash'; end if;
        if not exists(select 1 from public.tt_products where id=offer.product_id and unlock_level<=c.level) then
          raise exception 'Product is locked or unavailable';
        end if;
        perform tt_private.engine_post(s.id,c.id,elapsed,key,'npc_'||offer.kind,-offer.cost_paise,0,offer.cost_paise,'Advisor: '||offer.kind||' / '||offer.product_id);
        if offer.kind='marketing' then
          -- Eight sales ticks at +25%; begin at next unprocessed tick boundary.
          due:=(elapsed/r.tick_seconds+1)*r.tick_seconds;
          insert into public.tt_marketing(session_id,company_id,opportunity_id,product_id,start_second,end_second,demand_percent)
            values(s.id,c.id,offer.id,offer.product_id,due,due+r.marketing_duration_seconds,r.marketing_demand_percent);
        else
          insert into public.tt_research(session_id,company_id,product_id,research_type,opportunity_id,completed_second)
            values(s.id,c.id,offer.product_id,offer.research_type,offer.id,elapsed);
        end if;
        update public.tt_opportunities set status='accepted' where id=offer.id;
      end if;
    when 'set_line' then
      product_name:=p_body->>'product';
      target:=tt_private.action_int(p_body,'target',1,lv.warehouse_capacity);
      if p_body<>jsonb_build_object('line',line,'product',product_name,'target',target) then raise exception 'Invalid line settings'; end if;
      select * into p from public.tt_products where id=product_name and unlock_level<=c.level;
      if not found then raise exception 'Product is locked or unavailable'; end if;
      update public.tt_production_lines set product_id=p.id,enabled=true,inventory_target=target
        where session_id=s.id and company_id=c.id and line_no=line;
    when 'stop_line' then
      if p_body<>jsonb_build_object('line',line) then raise exception 'Invalid stop request'; end if;
      update public.tt_production_lines set enabled=false
        where session_id=s.id and company_id=c.id and line_no=line;
    when 'set_price' then
      product_name:=p_body->>'product'; strategy_name:=p_body->>'strategy';
      if p_body<>jsonb_build_object('product',product_name,'strategy',strategy_name) then raise exception 'Invalid pricing settings'; end if;
      if not exists(select 1 from public.tt_products where id=product_name and unlock_level<=c.level)
         or not exists(select 1 from public.tt_pricing where strategy=strategy_name) then raise exception 'Invalid or locked product/pricing'; end if;
      update public.tt_inventory set pricing_strategy=strategy_name
        where session_id=s.id and company_id=c.id and product_id=product_name;
    when 'hire' then
      department_name:=p_body->>'department'; quantity:=tt_private.action_int(p_body,'quantity',1,30);
      if p_body<>jsonb_build_object('department',department_name,'quantity',quantity) then raise exception 'Invalid hiring request'; end if;
      if department_name is null or department_name not in ('production','sales','operations') then raise exception 'Invalid department'; end if;
      select sum(employee_count) into staff from public.tt_workforce where session_id=s.id and company_id=c.id;
      if staff+quantity>lv.employee_limit then raise exception 'Employee limit reached'; end if;
      cost:=r.hiring_cost_paise*quantity;
      if c.operating_arrears_paise>0 then raise exception 'Clear unpaid operating bills first'; end if;
      if c.cash_paise<cost then raise exception 'Insufficient cash'; end if;
      perform tt_private.engine_post(s.id,c.id,elapsed,key,'hire',-cost,0,cost,'Employee hiring');
      update public.tt_workforce set employee_count=employee_count+quantity
        where session_id=s.id and company_id=c.id and department=department_name;
    when 'move_staff' then
      department_name:=p_body->>'from'; destination:=p_body->>'to';
      quantity:=tt_private.action_int(p_body,'quantity',1,30);
      if p_body<>jsonb_build_object('from',department_name,'to',destination,'quantity',quantity) then raise exception 'Invalid reassignment request'; end if;
      if department_name is null or destination is null or department_name=destination or
         department_name not in ('production','sales','operations') or destination not in ('production','sales','operations') then
        raise exception 'Choose two different departments'; end if;
      select employee_count into strict from_staff from public.tt_workforce
        where session_id=s.id and company_id=c.id and department=department_name;
      if from_staff<quantity then raise exception 'Not enough employees in source department'; end if;
      update public.tt_workforce set employee_count=employee_count-quantity where session_id=s.id and company_id=c.id and department=department_name;
      update public.tt_workforce set employee_count=employee_count+quantity where session_id=s.id and company_id=c.id and department=destination;
    when 'borrow' then
      if p_body<>'{}'::jsonb then raise exception 'Invalid loan request'; end if;
      if elapsed>=r.duration_seconds-r.loan_cutoff_seconds then raise exception 'Loan unavailable in final five minutes'; end if;
      if c.cash_paise>=r.loan_cash_threshold_paise then raise exception 'Loan only available below cash threshold'; end if;
      if exists(select 1 from public.tt_loans where session_id=s.id and company_id=c.id) then raise exception 'Emergency loan already used'; end if;
      insert into public.tt_loans(session_id,company_id,principal_paise,repayment_paise,outstanding_paise,issued_second)
        values(s.id,c.id,r.loan_amount_paise,r.loan_repayment_paise,r.loan_repayment_paise,elapsed);
      -- Principal is never profit; entire finance charge is recognized once on issuance.
      perform tt_private.engine_post(s.id,c.id,elapsed,key,'loan_issued',r.loan_amount_paise,0,
        r.loan_repayment_paise-r.loan_amount_paise,'Emergency loan and finance charge');
    when 'repay' then
      if p_body<>'{}'::jsonb then raise exception 'Invalid repayment request'; end if;
      select * into loan from public.tt_loans where session_id=s.id and company_id=c.id;
      if not found or loan.outstanding_paise=0 then raise exception 'No outstanding loan'; end if;
      if c.operating_arrears_paise>0 then raise exception 'Clear unpaid operating bills first'; end if;
      if c.cash_paise<loan.outstanding_paise then raise exception 'Insufficient cash for full repayment'; end if;
      perform tt_private.engine_post(s.id,c.id,elapsed,key,'loan_repaid',-loan.outstanding_paise,0,0,'Repay emergency loan');
      update public.tt_loans set outstanding_paise=0 where session_id=s.id and company_id=c.id;
    when 'upgrade_company','upgrade_machine','upgrade_workstation' then
      expected_level:=tt_private.action_int(p_body,'level',1,2);
      if p_action='upgrade_company' then
        if p_body<>jsonb_build_object('level',expected_level) then raise exception 'Invalid company upgrade'; end if;
        upgrade_kind:='company'; current_level:=c.level;
        if current_level<>expected_level then raise exception 'Company level changed; refresh'; end if;
        select upgrade_cost_paise,construction_seconds into strict cost,duration from public.tt_levels where level=current_level+1;
      elsif p_action='upgrade_machine' then
        if p_body<>jsonb_build_object('line',line,'level',expected_level) then raise exception 'Invalid machine upgrade'; end if;
        upgrade_kind:='machine'; current_level:=ln.machine_level;
        if current_level<>expected_level then raise exception 'Machine level changed; refresh'; end if;
        cost:=case current_level when 1 then r.machine_level2_cost_paise else r.machine_level3_cost_paise end;
        duration:=case current_level when 1 then r.equipment_level2_seconds else r.equipment_level3_seconds end;
      else
        department_name:=p_body->>'department';
        if p_body<>jsonb_build_object('department',department_name,'level',expected_level) then raise exception 'Invalid workstation upgrade'; end if;
        select * into w from public.tt_workstations where session_id=s.id and company_id=c.id and department=department_name;
        if not found then raise exception 'Invalid department'; end if;
        upgrade_kind:='workstation'; current_level:=w.level;
        if current_level<>expected_level then raise exception 'Workstation level changed; refresh'; end if;
        cost:=case current_level when 1 then r.workstation_level2_cost_paise else r.workstation_level3_cost_paise end;
        duration:=case current_level when 1 then r.equipment_level2_seconds else r.equipment_level3_seconds end;
      end if;
      if current_level>=3 then raise exception 'Maximum upgrade level'; end if;
      if exists(select 1 from public.tt_upgrades u where u.session_id=s.id and u.company_id=c.id and u.status='pending'
        and u.kind=upgrade_kind and (upgrade_kind='company' or (upgrade_kind='machine' and u.line_no=line)
          or (upgrade_kind='workstation' and u.department=department_name))) then raise exception 'Upgrade already in progress'; end if;
      due:=((elapsed+duration+r.tick_seconds-1)/r.tick_seconds)*r.tick_seconds;
      if due>r.duration_seconds then raise exception 'Not enough remaining time for upgrade'; end if;
      if c.operating_arrears_paise>0 then raise exception 'Clear unpaid operating bills first'; end if;
      if c.cash_paise<cost then raise exception 'Insufficient cash'; end if;
      -- Capital expenditure is not an immediate profit expense. Module 13 values paid upgrades.
      perform tt_private.engine_post(s.id,c.id,elapsed,key,'upgrade_'||upgrade_kind,-cost,0,0,'Capital upgrade');
      insert into public.tt_upgrades(session_id,company_id,kind,line_no,department,from_level,to_level,cost_paise,start_second,due_second)
        values(s.id,c.id,upgrade_kind,case when upgrade_kind='machine' then line end,
          case when upgrade_kind='workstation' then department_name end,current_level,current_level+1,cost,elapsed,due);
    else raise exception 'Unknown business action';
  end case;
  update public.tt_companies set state_version=state_version+1,updated_at=clock_timestamp() where id=c.id;
  response:=jsonb_build_object('ok',true,'action',p_action,'requestId',p_request_id,'elapsed',elapsed,
    'cash',(select cash_paise from public.tt_companies where id=c.id),'due',due);
  insert into tt_private.action_receipts(session_id,company_id,request_id,action_name,request_body,response_body)
    values(s.id,c.id,p_request_id,p_action,p_body,response);
  return response;
end $$;
create or replace function tt_private.engine_advance(p_session uuid,p_now timestamptz,p_max_ticks integer default 20)
returns integer language plpgsql set search_path='' as $$
declare s public.tt_sessions%rowtype; target integer; n integer; c uuid; e public.tt_market_events%rowtype; elapsed integer;
begin
  if p_max_ticks not between 1 and 240 then raise exception 'Invalid catch-up bound'; end if;
  select * into strict s from public.tt_sessions where id=p_session for update;
  if s.status not in ('running','market_event') then return s.processed_tick; end if;
  elapsed:=tt_private.engine_elapsed(s,p_now);
  target:=least(elapsed/30,s.processed_tick+p_max_ticks);
  if s.status='market_event' then
    select * into strict e from public.tt_market_events where session_id=s.id and status='open';
  end if;
  for n in s.processed_tick+1..target loop
    if s.status='market_event' and n*30>=e.deadline_second then
      perform tt_private.market_resolve(s.id,e.id); s.status:='running';
    end if;
    insert into tt_private.tick_runs(session_id,tick_no) values(s.id,n);
    for c in select id from public.tt_companies where session_id=s.id order by slot loop
      perform tt_private.engine_company_tick(s.id,c,n);
    end loop;
    perform tt_private.npc_tick(s.id,n*30,s.status='running' and n=target and n=elapsed/30);
    update public.tt_sessions set processed_tick=n where id=s.id;
  end loop;
  -- Deadline can fall between ticks. Resolve only after every earlier tick is processed.
  if s.status='market_event' and elapsed>=e.deadline_second and target>=(e.deadline_second-1)/30 then
    perform tt_private.market_resolve(s.id,e.id); s.status:='running';
  end if;
  if target=s.duration_seconds/30 and s.status='running' then
    update public.tt_sessions set status='finished',elapsed_at_anchor_seconds=s.duration_seconds,clock_anchor_at=null,finished_at=p_now where id=s.id;
  end if;
  return greatest(s.processed_tick,target);
end $$;
create or replace function public.tt_market_trigger(p_session_id uuid,p_template_id text)
returns uuid language plpgsql security definer set search_path='' as $$
declare s public.tt_sessions%rowtype; tpl tt_private.market_templates%rowtype;
  eid uuid; elapsed integer; t timestamptz;
begin
  if auth.uid() is null or not tt_private.is_admin(p_session_id) then
    raise exception 'Administrator membership required' using errcode='42501';
  end if;
  select * into strict s from public.tt_sessions where id=p_session_id for update;
  select id into eid from public.tt_market_events where session_id=s.id and template_id=p_template_id;
  if found then return eid; end if; -- immutable template per session, safe retry
  if s.status<>'running' then raise exception 'Market launch requires running competition'; end if;
  if exists(select 1 from public.tt_market_events where session_id=s.id and status='open') then
    raise exception 'A market decision is already open';
  end if;
  select * into tpl from tt_private.market_templates where id=p_template_id;
  if not found then raise exception 'Unknown market situation'; end if;
  t:=clock_timestamp(); elapsed:=tt_private.engine_elapsed(s,t);
  if elapsed>s.duration_seconds-60 then raise exception 'Less than 60 seconds remain'; end if;
  if elapsed/30-s.processed_tick>20 then raise exception 'Engine catching up; wait and retry'; end if;
  perform tt_private.engine_advance(s.id,t,20);
  select * into strict s from public.tt_sessions where id=s.id;
  t:=clock_timestamp(); elapsed:=tt_private.engine_elapsed(s,t);
  if s.status<>'running' or elapsed>s.duration_seconds-60 then raise exception 'Less than 60 seconds remain'; end if;
  insert into public.tt_market_events(session_id,template_id,title,description,start_second,deadline_second)
    values(s.id,tpl.id,tpl.title,tpl.description,elapsed,elapsed+60) returning id into eid;
  insert into public.tt_market_options(session_id,event_id,choice_no,label,description)
    select s.id,eid,choice_no,label,description from tt_private.market_template_options where template_id=tpl.id;
  -- Restore the decision time lost by optional advisor offers, except at game end.
  update public.tt_opportunities set expires_second=least(s.duration_seconds,expires_second+60)
    where session_id=s.id and status='offered' and expires_second>elapsed;
  update public.tt_sessions set status='market_event',elapsed_at_anchor_seconds=elapsed,clock_anchor_at=t where id=s.id;
  insert into tt_private.admin_audit(session_id,actor_id,request_id,action_name,details)
    values(s.id,auth.uid(),gen_random_uuid(),'market_trigger',jsonb_build_object('event',eid,'template',tpl.id,'deadline',elapsed+60));
  return eid;
end $$;
create or replace function public.tt_engine_control(p_session_id uuid,p_request_id uuid,p_command text)
returns text language plpgsql security definer set search_path='' as $$
declare s public.tt_sessions%rowtype; t timestamptz; prior record; elapsed integer; done integer; seconds integer; slot_no integer; account_id uuid; total integer;
begin
  if auth.uid() is null or not tt_private.is_admin(p_session_id) then
    raise exception 'Administrator membership required' using errcode='42501';
  end if;
  if p_request_id is null or p_command is null or (p_command not in ('start','pause','resume','finish','add_team16','add_team17') and p_command !~ '^duration:[0-9]{2,3}$') then
    raise exception 'Invalid clock command';
  end if;
  select * into strict s from public.tt_sessions where id=p_session_id for update;
  select action_name,details into prior from tt_private.admin_audit where session_id=s.id and request_id=p_request_id;
  if found then
    if prior.action_name<>('engine_'||p_command) then raise exception 'Request ID already used'; end if;
    return prior.details->>'status';
  end if;
  if p_command in ('start','resume') and not tt_private.rehearsal_cron_active() then
    raise exception 'Enable the 30-second engine Cron job first';
  end if;
  t:=clock_timestamp();
  select count(*) into total from public.tt_companies where session_id=s.id;
  if p_command like 'duration:%' or p_command in ('add_team16','add_team17') then
    if s.status<>'waiting' or s.processed_tick<>0 or s.elapsed_at_anchor_seconds<>0 or s.started_at is not null then
      raise exception 'Settings locked after competition starts';
    end if;
    if p_command like 'duration:%' then
      seconds:=split_part(p_command,':',2)::integer*60;
      if seconds not between 900 and 7200 or seconds%300<>0 then
        raise exception 'Choose 15–120 minutes in 5-minute increments';
      end if;
      update public.tt_sessions set duration_seconds=seconds where id=s.id;
    else
      slot_no:=right(p_command,2)::integer;
      if slot_no<>total+1 then raise exception 'Extra teams must be added in slot order (16, then 17)'; end if;
      select id into account_id from auth.users where lower(email)='team'||slot_no::text||'@techtycoon.example'
        and email_confirmed_at is not null and deleted_at is null and not coalesce(is_anonymous,false);
      if account_id is null then raise exception 'Create and confirm the extra team Auth account in Supabase first'; end if;
      if exists(select 1 from public.tt_memberships where session_id=s.id and user_id=account_id) then
        raise exception 'Account already assigned';
      end if;
      perform tt_private.initialize_team(s.id,account_id,slot_no);
    end if;
  elsif p_command='start' then
    if s.status<>'waiting' or s.processed_tick<>0 or s.elapsed_at_anchor_seconds<>0 then raise exception 'Competition is not waiting'; end if;
    if total not between 15 and 17 or (select count(*) from public.tt_companies where session_id=s.id and name is not null)<>total
      or (select count(*) from public.tt_memberships where session_id=s.id and role='team')<>total then
      raise exception 'All assigned companies must be registered';
    end if;
    update public.tt_sessions set status='running',started_at=t,clock_anchor_at=t where id=s.id;
  elsif p_command='pause' then
    if s.status not in ('running','market_event') then raise exception 'Only an active competition can be paused'; end if;
    elapsed:=tt_private.engine_elapsed(s,t);
    if elapsed/30-s.processed_tick>20 then raise exception 'Engine catching up; wait and retry'; end if;
    done:=tt_private.engine_advance(s.id,t,20);
    if done<s.duration_seconds/30 then
      update public.tt_sessions set status='paused',elapsed_at_anchor_seconds=elapsed,clock_anchor_at=null where id=s.id;
    end if;
  elsif p_command='finish' then
    if s.status<>'paused' or exists(select 1 from public.tt_market_events where session_id=s.id and status='open') then
      raise exception 'Pause the competition and settle any open market before ending early';
    end if;
    if s.processed_tick=0 then raise exception 'At least one tick must be processed before early finish'; end if;
    update public.tt_sessions set status='finished',clock_anchor_at=null,finished_at=t where id=s.id;
    update public.tt_opportunities set status='expired' where session_id=s.id and status='offered';
  else
    if s.status<>'paused' then raise exception 'Only a paused competition can resume'; end if;
    update public.tt_sessions set status=case when exists(select 1 from public.tt_market_events where session_id=s.id and status='open') then 'market_event' else 'running' end,clock_anchor_at=t where id=s.id;
  end if;
  select * into strict s from public.tt_sessions where id=p_session_id;
  insert into tt_private.admin_audit(session_id,actor_id,request_id,action_name,details)
    values(s.id,auth.uid(),p_request_id,'engine_'||p_command,jsonb_build_object('status',s.status,'durationSeconds',s.duration_seconds,'processedTick',s.processed_tick,'elapsed',s.elapsed_at_anchor_seconds));
  return s.status;
end $$;
create or replace function public.tt_engine_snapshot(p_session_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare s public.tt_sessions%rowtype; m public.tt_memberships%rowtype; result jsonb; market jsonb;
begin
  select * into m from public.tt_memberships where session_id=p_session_id and user_id=auth.uid();
  if not found then raise exception 'Membership required' using errcode='42501'; end if;
  select * into strict s from public.tt_sessions where id=p_session_id;
  select jsonb_build_object('status',s.status,'elapsed',tt_private.engine_elapsed(s,statement_timestamp()),
    'processedTick',s.processed_tick,'durationSeconds',s.duration_seconds,'rehearsal',s.is_rehearsal,'companies',coalesce(jsonb_agg(jsonb_build_object(
      'id',c.id,'slot',c.slot,'name',c.name,'cash',c.cash_paise,'profit',c.cumulative_profit_paise,
      'revenue',c.cumulative_revenue_paise,'expenses',c.cumulative_expense_paise,
      'arrears',c.operating_arrears_paise,'satisfaction',c.satisfaction,'efficiency',c.efficiency_bp,
      'level',c.level) order by c.slot),'[]'::jsonb)) into result
    from public.tt_companies c where c.session_id=s.id and (m.role='admin' or c.id=m.company_id);
  if m.role='admin' then
    result:=result||jsonb_build_object('schedulerActive',tt_private.rehearsal_cron_active());
  end if;
  if m.role='team' then
    result:=result||jsonb_build_object(
      'advisorOffer',(select jsonb_build_object('id',id,'product',product_id,'kind',kind,
        'researchType',research_type,'cost',cost_paise,'offered',offered_second,'expires',expires_second)
        from public.tt_opportunities where session_id=s.id and company_id=m.company_id and status='offered'
          and expires_second>tt_private.engine_elapsed(s,statement_timestamp())
          and s.status in ('running','paused','market_event')),
      'advisorMarketing',(select coalesce(jsonb_agg(jsonb_build_object('product',product_id,'start',start_second,'end',end_second)
          order by end_second),'[]'::jsonb) from public.tt_marketing
        where session_id=s.id and company_id=m.company_id and end_second>tt_private.engine_elapsed(s,statement_timestamp())),
      'advisorResearch',(select coalesce(jsonb_agg(jsonb_build_object('product',product_id,'type',research_type)
          order by product_id,research_type),'[]'::jsonb) from public.tt_research
        where session_id=s.id and company_id=m.company_id),
      'inventory',(select coalesce(jsonb_agg(jsonb_build_object('product',product_id,'quantity',quantity,
        'sold',units_sold,'pricing',pricing_strategy) order by product_id),'[]'::jsonb) from public.tt_inventory
        where session_id=s.id and company_id=m.company_id),
      'lines',(select coalesce(jsonb_agg(jsonb_build_object('line',line_no,'product',product_id,
        'enabled',enabled,'target',inventory_target,'machineLevel',machine_level,'batchProduct',batch_product_id,'quantity',batch_quantity,'due',batch_due_second) order by line_no),'[]'::jsonb)
        from public.tt_production_lines where session_id=s.id and company_id=m.company_id),
      'workforce',(select jsonb_agg(jsonb_build_object('department',department,'count',employee_count) order by department)
        from public.tt_workforce where session_id=s.id and company_id=m.company_id),
      'workstations',(select jsonb_agg(jsonb_build_object('department',department,'level',level) order by department)
        from public.tt_workstations where session_id=s.id and company_id=m.company_id),
      'upgrades',(select coalesce(jsonb_agg(jsonb_build_object('kind',kind,'line',line_no,'department',department,
          'toLevel',to_level,'due',due_second) order by due_second,id),'[]'::jsonb)
        from public.tt_upgrades where session_id=s.id and company_id=m.company_id and status='pending'),
      'loan',(select jsonb_build_object('principal',principal_paise,'outstanding',outstanding_paise)
        from public.tt_loans where session_id=s.id and company_id=m.company_id),
      'products',(select jsonb_agg(jsonb_build_object('id',id,'name',name,'unlockLevel',unlock_level,'cost',cost_paise,
          'price',price_paise,'batch',batch,'duration',duration_seconds) order by unlock_level,price_paise)
        from public.tt_products),
      'levels',(select jsonb_agg(jsonb_build_object('level',level,'name',name,'cost',upgrade_cost_paise,'duration',construction_seconds,
          'employeeLimit',employee_limit,'lines',production_lines,'warehouse',warehouse_capacity) order by level)
        from public.tt_levels),
      'rules',(select jsonb_build_object('hireCost',hiring_cost_paise,'salary',salary_per_employee_paise,
        'machineCosts',jsonb_build_array(machine_level2_cost_paise,machine_level3_cost_paise),
        'workstationCosts',jsonb_build_array(workstation_level2_cost_paise,workstation_level3_cost_paise),
        'equipmentSeconds',jsonb_build_array(equipment_level2_seconds,equipment_level3_seconds),
        'loanAmount',loan_amount_paise,'loanRepayment',loan_repayment_paise,'loanThreshold',loan_cash_threshold_paise,
        'loanCutoff',loan_cutoff_seconds) from public.tt_rules where singleton));
  end if;
  select jsonb_build_object('id',e.id,'title',e.title,'description',e.description,
    'start',e.start_second,'deadline',e.deadline_second,
    'options',(select jsonb_agg(jsonb_build_object('choice',o.choice_no,'label',o.label,'description',o.description) order by o.choice_no)
      from public.tt_market_options o where o.session_id=s.id and o.event_id=e.id),
    'submittedChoice',(select d.choice_no from public.tt_market_decisions d where d.session_id=s.id and d.event_id=e.id and d.company_id=m.company_id))
    into market from public.tt_market_events e where e.session_id=s.id and e.status='open';
  result:=result||jsonb_build_object('marketEvent',market);
  if m.role='admin' then
    result:=result||jsonb_build_object(
      'marketTemplates',(select jsonb_agg(jsonb_build_object('id',t.id,'title',t.title,'description',t.description,
        'used',exists(select 1 from public.tt_market_events e where e.session_id=s.id and e.template_id=t.id),
        'options',(select jsonb_agg(jsonb_build_object('choice',o.choice_no,'label',o.label,'description',o.description) order by o.choice_no)
          from tt_private.market_template_options o where o.template_id=t.id)) order by t.id) from tt_private.market_templates t),
      'marketSubmitted',(select count(*) from public.tt_market_decisions d where d.session_id=s.id and d.event_id=(market->>'id')::uuid));
  else
    result:=result||jsonb_build_object('marketResult',(select jsonb_build_object('id',e.id,'title',e.title,'choice',d.choice_no,
      'timedOut',d.timed_out,'label',o.label,'resolved',d.resolved_second,'outcome',d.outcome)
      from public.tt_market_decisions d join public.tt_market_events e on e.session_id=d.session_id and e.id=d.event_id
      join public.tt_market_options o on o.session_id=d.session_id and o.event_id=d.event_id and o.choice_no=(d.outcome->>'appliedChoice')::integer
      where d.session_id=s.id and d.company_id=m.company_id and d.resolved_second is not null
      order by d.resolved_second desc,e.id desc limit 1));
  end if;
  return result;
end $$;
create or replace function public.tt_sync_snapshot(p_session_id uuid,p_revision text default null)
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
  revision:=md5(jsonb_build_array(s.id,m.user_id,m.role,s.status,s.processed_tick,s.is_rehearsal,s.duration_seconds,
    s.clock_anchor_at,s.elapsed_at_anchor_seconds,versions,open_event,decision,submitted,scheduler,used_events,offers,campaigns)::text);
  if p_revision is distinct from revision then
    payload:=public.tt_engine_snapshot(s.id);
  end if;
  return jsonb_build_object('revision',revision,'elapsed',sec,'status',s.status,
    'processedTick',s.processed_tick,'snapshot',payload);
end $$;
update tt_private.schema_version set version=10 where singleton;
commit;
