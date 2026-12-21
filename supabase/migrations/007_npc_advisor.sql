-- Module 9: server-authoritative optional NPC advisor. Apply once after schema 6.
begin;
do $$
begin
  if public.tt_schema_version()<>6 then raise exception 'Schema 6 required'; end if;
  if exists(select 1 from public.tt_sessions where status in ('running','paused','market_event')) then
    raise exception 'Do not migrate during a competition';
  end if;
  if tt_private.rehearsal_cron_active() then raise exception 'Deactivate engine Cron first'; end if;
end $$;
alter table tt_private.npc_schedule add column dispatched_second integer
  check(dispatched_second between due_second and 5400);

-- Caller holds the session lock. One shared random interval, category and product permutation.
create function tt_private.npc_enqueue(p_session uuid,p_sequence integer,p_after integer)
returns void language plpgsql set search_path='' as $$
declare r public.tt_rules%rowtype; due integer; k text; rt text; products text[];
begin
  select * into strict r from public.tt_rules where singleton;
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

-- Expire at tick boundaries; exact-time rejection also enforced in action RPC.
-- Catch-up can never generate a burst of historical offers. Market events defer new
-- dispatch until the next current running tick. Next interval is measured from dispatch.
create function tt_private.npc_tick(p_session uuid,p_second integer,p_dispatch boolean)
returns void language plpgsql set search_path='' as $$
declare r public.tt_rules%rowtype; q tt_private.npc_schedule%rowtype;
begin
  update public.tt_opportunities set status='expired'
    where session_id=p_session and status='offered' and expires_second<=p_second;
  if not p_dispatch then return; end if;
  select * into strict r from public.tt_rules where singleton;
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

create or replace function tt_private.engine_advance(p_session uuid,p_now timestamptz,p_max_ticks integer default 20)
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
    perform tt_private.npc_tick(s.id,n*30,s.status='running' and n=target
      and n=tt_private.engine_elapsed(s,p_now)/30);
    update public.tt_sessions set processed_tick=n where id=s.id;
  end loop;
  if target=180 and s.status='running' then
    update public.tt_sessions set status='finished',elapsed_at_anchor_seconds=5400,clock_anchor_at=null,
      finished_at=p_now where id=s.id;
  end if;
  return greatest(s.processed_tick,target);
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
  if elapsed>=5400 then raise exception 'Competition time is over'; end if;
  if elapsed/30-s.processed_tick>20 then raise exception 'Engine catching up; wait and retry'; end if;
  perform tt_private.engine_advance(s.id,t,20);
  select * into strict c from public.tt_companies where session_id=s.id and id=m.company_id for update;
  if c.name is null then raise exception 'Company registration required'; end if;
  select * into strict r from public.tt_rules where singleton;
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

create or replace function public.tt_engine_snapshot(p_session_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare s public.tt_sessions%rowtype; m public.tt_memberships%rowtype; result jsonb;
begin
  select * into m from public.tt_memberships where session_id=p_session_id and user_id=auth.uid();
  if not found then raise exception 'Membership required' using errcode='42501'; end if;
  select * into strict s from public.tt_sessions where id=p_session_id;
  select jsonb_build_object('status',s.status,'elapsed',tt_private.engine_elapsed(s,statement_timestamp()),
    'processedTick',s.processed_tick,'rehearsal',s.is_rehearsal,'companies',coalesce(jsonb_agg(jsonb_build_object(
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
  return result;
end $$;



revoke all on function tt_private.npc_enqueue(uuid,integer,integer),tt_private.npc_tick(uuid,integer,boolean) from public,anon,authenticated;
update tt_private.schema_version set version=7 where singleton;
commit;
