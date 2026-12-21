-- Module 5. Apply once as postgres after Module 4 and before gameplay.
begin;
do $$
begin
  if public.tt_schema_version()<>4 then raise exception 'Schema 4 required'; end if;
  if exists(select 1 from public.tt_sessions where status in ('running','paused','market_event')) then
    raise exception 'Do not migrate during a competition';
  end if;
end $$;

-- Proposed economy constants: review and balance before event.
alter table public.tt_rules
  add column salary_per_employee_paise bigint not null default 250000 check(salary_per_employee_paise>=0);
alter table public.tt_levels
  add column monthly_overhead_paise bigint not null default 0 check(monthly_overhead_paise>=0);
update public.tt_levels set monthly_overhead_paise=case level when 1 then 2000000 when 2 then 3500000 else 5000000 end;
alter table public.tt_companies
  add column operating_arrears_paise bigint not null default 0 check(operating_arrears_paise>=0),
  add column month_demand_units bigint not null default 0 check(month_demand_units>=0),
  add column month_sold_units bigint not null default 0 check(month_sold_units>=0),
  add column efficiency_sum_bp bigint not null default 0 check(efficiency_sum_bp>=0);

-- Private accounting primitive. Caller must hold session row lock.
-- A duplicate ledger key FAILS the enclosing transaction; no partial/double credit.
create function tt_private.engine_post(
  p_session uuid,p_company uuid,p_second integer,p_key text,p_kind text,
  p_cash bigint,p_revenue bigint,p_expense bigint,p_description text
) returns void language plpgsql set search_path='' as $$
declare v_balance bigint;
begin
  if p_revenue<0 or p_expense<0 then raise exception 'Negative accounting input'; end if;
  update public.tt_companies
     set cash_paise=cash_paise+p_cash,
         cumulative_revenue_paise=cumulative_revenue_paise+p_revenue,
         cumulative_expense_paise=cumulative_expense_paise+p_expense,
         cumulative_profit_paise=cumulative_profit_paise+p_revenue-p_expense
   where session_id=p_session and id=p_company
   returning cash_paise into strict v_balance;
  insert into public.tt_transactions(session_id,company_id,kind,cash_delta_paise,profit_delta_paise,
    balance_after_paise,simulation_second,idempotency_key,description)
  values(p_session,p_company,p_kind,p_cash,p_revenue-p_expense,v_balance,p_second,p_key,p_description);
end $$;

create function tt_private.engine_elapsed(p_session public.tt_sessions,p_now timestamptz)
returns integer language sql stable set search_path='' as $$
  select least(5400,greatest(0,($1).elapsed_at_anchor_seconds+
    case when ($1).status in ('running','market_event')
      then greatest(0, floor(extract(epoch from ($2-($1).clock_anchor_at)))::integer)
      else 0 end));
$$;

-- One company at a single deterministic 30-second boundary.
-- Ordering: complete upgrades, receive batches, sell, bills/arrears, launch next batches, metrics.
create function tt_private.engine_company_tick(p_session uuid,p_company uuid,p_tick integer)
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

-- All teams and each tick are committed atomically with the tick journal.
-- Caller supplies a fixed server time; private only. Bounded catch-up, no skip.
create function tt_private.engine_advance(p_session uuid,p_now timestamptz,p_max_ticks integer default 20)
returns integer language plpgsql set search_path='' as $$
declare s public.tt_sessions%rowtype; target integer; n integer; c uuid; deadline integer;
begin
  if p_max_ticks not between 1 and 180 then raise exception 'Invalid catch-up bound'; end if;
  select * into strict s from public.tt_sessions where id=p_session for update;
  if s.status not in ('running','market_event') then return s.processed_tick; end if;
  target:=least(tt_private.engine_elapsed(s,p_now)/30,s.processed_tick+p_max_ticks);
  -- Module 10 must resolve market effects before processing its deadline boundary.
  if s.status='market_event' then
    select deadline_second into strict deadline from public.tt_market_events where session_id=s.id and status='open';
    target:=least(target,(deadline-1)/30);
  end if;
  for n in s.processed_tick+1..target loop
    insert into tt_private.tick_runs(session_id,tick_no) values(s.id,n);
    for c in select id from public.tt_companies where session_id=s.id order by slot loop
      perform tt_private.engine_company_tick(s.id,c,n);
    end loop;
    update public.tt_sessions set processed_tick=n where id=s.id;
  end loop;
  if target=180 and s.status='running' then
    update public.tt_sessions set status='finished',elapsed_at_anchor_seconds=5400,clock_anchor_at=null,
      finished_at=p_now where id=s.id;
  end if;
  return greatest(s.processed_tick,target);
end $$;

-- Cron is the only automatic writer. SKIP LOCKED avoids competing with a manual action.
create function tt_private.engine_cron() returns integer language plpgsql set search_path='' as $$
declare s uuid;
begin
  select id into s from public.tt_sessions where status in ('running','market_event')
    for update skip locked;
  if s is null then return 0; end if;
  return tt_private.engine_advance(s,clock_timestamp(),20);
end $$;

-- Admin-only clock transitions. Not wired to player UI until actions are available.
-- Request UUID retry semantics: same command returns stored result, different command rejected.
create function public.tt_engine_control(p_session_id uuid,p_request_id uuid,p_command text)
returns text language plpgsql security definer set search_path='' as $$
declare s public.tt_sessions%rowtype; t timestamptz; prior record; elapsed integer; done integer;
begin
  if auth.uid() is null or not tt_private.is_admin(p_session_id) then
    raise exception 'Administrator membership required' using errcode='42501';
  end if;
  if p_request_id is null or p_command is null or p_command not in ('start','pause','resume') then
    raise exception 'Invalid clock command';
  end if;
  select * into strict s from public.tt_sessions where id=p_session_id for update;
  select action_name,details into prior from tt_private.admin_audit where session_id=s.id and request_id=p_request_id;
  if found then
    if prior.action_name<>('engine_'||p_command) then raise exception 'Request ID already used'; end if;
    return prior.details->>'status';
  end if;
  t:=clock_timestamp();
  if p_command='start' then
    if s.status<>'waiting' or s.processed_tick<>0 or s.elapsed_at_anchor_seconds<>0 then raise exception 'Competition is not waiting'; end if;
    if (select count(*) from public.tt_companies where session_id=s.id and name is not null)<>15
      or (select count(*) from public.tt_memberships where session_id=s.id and role='team')<>15 then
      raise exception 'All 15 companies must be registered';
    end if;
    update public.tt_sessions set status='running',started_at=t,clock_anchor_at=t where id=s.id;
  elsif p_command='pause' then
    if s.status<>'running' then raise exception 'Only a running competition can be paused'; end if;
    elapsed:=tt_private.engine_elapsed(s,t);
    if elapsed/30-s.processed_tick>20 then raise exception 'Engine catching up; wait and retry'; end if;
    done:=tt_private.engine_advance(s.id,t,20);
    if done<180 then
      update public.tt_sessions set status='paused',elapsed_at_anchor_seconds=elapsed,clock_anchor_at=null where id=s.id;
    end if;
  else
    if s.status<>'paused' then raise exception 'Only a paused competition can resume'; end if;
    update public.tt_sessions set status='running',clock_anchor_at=t where id=s.id;
  end if;
  select * into strict s from public.tt_sessions where id=p_session_id;
  insert into tt_private.admin_audit(session_id,actor_id,request_id,action_name,details)
    values(s.id,auth.uid(),p_request_id,'engine_'||p_command,jsonb_build_object('status',s.status));
  return s.status;
end $$;

-- A single read RPC: explicit membership/role scope, consistent database snapshot.
create function public.tt_engine_snapshot(p_session_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare s public.tt_sessions%rowtype; m public.tt_memberships%rowtype; result jsonb;
begin
  select * into m from public.tt_memberships where session_id=p_session_id and user_id=auth.uid();
  if not found then raise exception 'Membership required' using errcode='42501'; end if;
  select * into strict s from public.tt_sessions where id=p_session_id;
  select jsonb_build_object('status',s.status,'elapsed',tt_private.engine_elapsed(s,statement_timestamp()),
    'processedTick',s.processed_tick,'companies',coalesce(jsonb_agg(jsonb_build_object(
      'id',c.id,'slot',c.slot,'name',c.name,'cash',c.cash_paise,'profit',c.cumulative_profit_paise,
      'revenue',c.cumulative_revenue_paise,'expenses',c.cumulative_expense_paise,
      'arrears',c.operating_arrears_paise,'satisfaction',c.satisfaction,'efficiency',c.efficiency_bp,
      'level',c.level) order by c.slot),'[]'::jsonb)) into result
    from public.tt_companies c where c.session_id=s.id and (m.role='admin' or c.id=m.company_id);
  if m.role='team' then
    result:=result||jsonb_build_object(
      'inventory',(select coalesce(jsonb_agg(jsonb_build_object('product',product_id,'quantity',quantity,
        'sold',units_sold,'pricing',pricing_strategy) order by product_id),'[]'::jsonb) from public.tt_inventory
        where session_id=s.id and company_id=m.company_id),
      'lines',(select coalesce(jsonb_agg(jsonb_build_object('line',line_no,'product',product_id,
        'enabled',enabled,'quantity',batch_quantity,'due',batch_due_second) order by line_no),'[]'::jsonb)
        from public.tt_production_lines where session_id=s.id and company_id=m.company_id));
  end if;
  return result;
end $$;

revoke all on function tt_private.engine_post(uuid,uuid,integer,text,text,bigint,bigint,bigint,text),
  tt_private.engine_elapsed(public.tt_sessions,timestamptz),
  tt_private.engine_company_tick(uuid,uuid,integer),
  tt_private.engine_advance(uuid,timestamptz,integer),
  tt_private.engine_cron()
  from public,anon,authenticated;
revoke all on function public.tt_engine_control(uuid,uuid,text),public.tt_engine_snapshot(uuid) from public,anon,authenticated;
grant execute on function public.tt_engine_control(uuid,uuid,text),public.tt_engine_snapshot(uuid) to authenticated;
update tt_private.schema_version set version=5 where singleton;
commit;
