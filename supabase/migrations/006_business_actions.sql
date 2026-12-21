-- Apply once as postgres after Module 5 on the dedicated development database.
begin;
do $$
begin
  if public.tt_schema_version()<>5 then raise exception 'Schema 5 required'; end if;
  if exists(select 1 from public.tt_sessions where status in ('running','paused','market_event')) then
    raise exception 'Do not migrate during a competition';
  end if;
end $$;
alter table public.tt_sessions add column is_rehearsal boolean not null default false;
alter table public.tt_rules
 add column hiring_cost_paise bigint not null default 500000 check(hiring_cost_paise>0),
 add column machine_level2_cost_paise bigint not null default 5000000 check(machine_level2_cost_paise>0),
 add column machine_level3_cost_paise bigint not null default 10000000 check(machine_level3_cost_paise>0),
 add column workstation_level2_cost_paise bigint not null default 4000000 check(workstation_level2_cost_paise>0),
 add column workstation_level3_cost_paise bigint not null default 8000000 check(workstation_level3_cost_paise>0),
 add column equipment_level2_seconds integer not null default 60 check(equipment_level2_seconds>0),
 add column equipment_level3_seconds integer not null default 90 check(equipment_level3_seconds>0);

-- Strict numeric parser; reject missing, non-integer and out-of-range JSON before casting.
create function tt_private.action_int(p_body jsonb,p_key text,p_min integer,p_max integer)
returns integer language plpgsql immutable set search_path='' as $$
declare v text; n integer;
begin
  v:=p_body->>p_key;
  if jsonb_typeof(p_body->p_key) is distinct from 'number' or v is null or v !~ '^[0-9]{1,4}$' then
    raise exception 'Invalid %',p_key;
  end if;
  n:=v::integer;
  if n<p_min or n>p_max then raise exception 'Invalid %',p_key; end if;
  return n;
end $$;

-- A single transactional mutation API. Caller never provides a company ID, cost or clock.
create function public.tt_business_action(p_session_id uuid,p_request_id uuid,p_action text,p_body jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  m public.tt_memberships%rowtype; s public.tt_sessions%rowtype;
  c public.tt_companies%rowtype; r public.tt_rules%rowtype; lv public.tt_levels%rowtype;
  ln public.tt_production_lines%rowtype; p public.tt_products%rowtype;
  w public.tt_workstations%rowtype; loan public.tt_loans%rowtype;
  receipt tt_private.action_receipts%rowtype;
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

-- The production admin interface is Module 12. Until then the existing control
-- RPC may only operate on an explicitly marked rehearsal, with scheduler enabled for start/resume.
create function tt_private.rehearsal_cron_active() returns boolean
language plpgsql stable set search_path='' as $$
declare v boolean:=false;
begin
  if to_regclass('cron.job') is not null then
    execute 'select exists(select 1 from cron.job where jobname=$1 and active and schedule=$2 and command=$3)'
      into v using 'tech-tycoon-engine-30s','30 seconds','select tt_private.engine_cron();';
  end if;
  return v;
end $$;

create or replace function public.tt_engine_control(p_session_id uuid,p_request_id uuid,p_command text)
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
  if not s.is_rehearsal then raise exception 'Module 6 controls are limited to development rehearsals'; end if;
  if p_command in ('start','resume') and not tt_private.rehearsal_cron_active() then
    raise exception 'Enable the 30-second engine Cron job first';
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


revoke all on function tt_private.action_int(jsonb,text,integer,integer),tt_private.rehearsal_cron_active() from public,anon,authenticated;
revoke all on function public.tt_business_action(uuid,uuid,text,jsonb),public.tt_engine_control(uuid,uuid,text),public.tt_engine_snapshot(uuid) from public,anon,authenticated;
grant execute on function public.tt_business_action(uuid,uuid,text,jsonb),public.tt_engine_control(uuid,uuid,text),public.tt_engine_snapshot(uuid) to authenticated;
update tt_private.schema_version set version=6 where singleton;
commit;
