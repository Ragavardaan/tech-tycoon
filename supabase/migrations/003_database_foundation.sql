-- TECH TYCOON / Module 3 / apply once to the dedicated development project.
-- Atomic, fail-closed migration. No auth accounts, games, jobs or game actions are created.
begin;
create schema tt_private;
revoke all on schema tt_private from public, anon, authenticated;
-- Only named authorization helpers below are callable by authenticated users.
grant usage on schema tt_private to authenticated;

create table tt_private.schema_version (
  singleton boolean primary key default true check (singleton),
  version integer not null check (version > 0)
);
insert into tt_private.schema_version values (true, 3);

create table public.tt_rules (
  singleton boolean primary key default true check (singleton),
  team_limit smallint not null check (team_limit = 15),
  duration_seconds integer not null check (duration_seconds = 5400),
  tick_seconds integer not null check (tick_seconds = 30),
  month_seconds integer not null check (month_seconds = 300),
  starting_cash_paise bigint not null check (starting_cash_paise > 0),
  starting_satisfaction smallint not null check (starting_satisfaction between 0 and 100),
  starting_production smallint not null check (starting_production >= 0),
  starting_sales smallint not null check (starting_sales >= 0),
  starting_operations smallint not null check (starting_operations >= 0),
  market_decision_seconds integer not null check (market_decision_seconds = 60),
  npc_offer_seconds integer not null check (npc_offer_seconds = 120),
  npc_interval_min_seconds integer not null check (npc_interval_min_seconds > 0),
  npc_interval_max_seconds integer not null check (npc_interval_max_seconds >= npc_interval_min_seconds),
  marketing_demand_percent integer not null check (marketing_demand_percent > 0),
  marketing_duration_seconds integer not null check (marketing_duration_seconds > 0),
  research_cost_percent integer not null check (research_cost_percent between 1 and 100),
  research_demand_percent integer not null check (research_demand_percent >= 100),
  research_batch_percent integer not null check (research_batch_percent >= 100),
  loan_amount_paise bigint not null check (loan_amount_paise > 0),
  loan_repayment_paise bigint not null check (loan_repayment_paise >= loan_amount_paise),
  loan_cash_threshold_paise bigint not null check (loan_cash_threshold_paise >= 0),
  loan_cutoff_seconds integer not null check (loan_cutoff_seconds > 0 and loan_cutoff_seconds < duration_seconds),
  net_worth_weight smallint not null check (net_worth_weight between 0 and 100),
  profit_weight smallint not null check (profit_weight between 0 and 100),
  satisfaction_weight smallint not null check (satisfaction_weight between 0 and 100),
  efficiency_weight smallint not null check (efficiency_weight between 0 and 100),
  check (net_worth_weight + profit_weight + satisfaction_weight + efficiency_weight = 100)
);
insert into public.tt_rules values
(true,15,5400,30,300,100000000,70,5,3,2,60,120,360,480,125,240,90,110,120,20000000,22000000,10000000,300,50,25,15,10);

create table public.tt_levels (
  level smallint primary key check (level between 1 and 3),
  name text not null,
  upgrade_cost_paise bigint not null check (upgrade_cost_paise >= 0),
  construction_seconds integer not null check (construction_seconds >= 0),
  employee_limit smallint not null check (employee_limit > 0),
  production_lines smallint not null check (production_lines between 1 and 4),
  warehouse_capacity integer not null check (warehouse_capacity > 0)
);
insert into public.tt_levels values
(1,'Startup',0,0,14,2,300),
(2,'Enterprise',25000000,180,22,3,600),
(3,'Corporation',50000000,300,30,4,1000);

create table public.tt_products (
  id text primary key,
  name text not null,
  unlock_level smallint not null references public.tt_levels(level),
  cost_paise bigint not null check (cost_paise > 0),
  price_paise bigint not null check (price_paise > 0),
  batch integer not null check (batch > 0),
  duration_seconds integer not null check (duration_seconds > 0),
  demand_per_tick integer not null check (demand_per_tick > 0),
  marketing_cost_paise bigint not null check (marketing_cost_paise > 0),
  research_cost_paise bigint not null check (research_cost_paise > 0)
);
insert into public.tt_products values
('earbuds','Earbuds',1,60000,100000,60,30,30,1000000,3500000),
('smartwatch','Smartwatch',1,140000,220000,30,60,15,1500000,4500000),
('smartphone','Smartphone',1,600000,900000,10,60,5,2000000,6000000),
('tablet','Tablet',2,900000,1350000,6,90,3,2500000,8000000),
('laptop','Laptop',3,1800000,2600000,4,90,2,3000000,10000000);

create table public.tt_pricing (
  strategy text primary key check (strategy in ('budget','standard','premium')),
  price_percent integer not null check (price_percent > 0),
  demand_percent integer not null check (demand_percent > 0)
);
insert into public.tt_pricing values ('budget',90,130),('standard',100,100),('premium',115,70);

create table public.tt_sessions (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 100),
  status text not null default 'waiting' check (status in ('waiting','running','paused','market_event','finished','results_published')),
  -- Clock coordinates: accumulated active seconds at anchor, plus server elapsed
  -- time since anchor while running/market_event. Scheduler in Module 5.
  elapsed_at_anchor_seconds integer not null default 0 check (elapsed_at_anchor_seconds between 0 and 5400),
  clock_anchor_at timestamptz,
  processed_tick integer not null default 0 check (processed_tick between 0 and 180),
  started_at timestamptz,
  finished_at timestamptz,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  check (status not in ('running','market_event') or clock_anchor_at is not null),
  check (status not in ('finished','results_published') or finished_at is not null),
  check (status <> 'results_published' or published_at is not null)
);
-- One live competition per dedicated database, while retaining past results.
create unique index tt_one_live_session on public.tt_sessions ((true))
where status in ('waiting','running','paused','market_event');

create table public.tt_companies (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.tt_sessions(id),
  slot smallint not null check (slot between 1 and 15),
  name text not null check (length(trim(name)) between 1 and 80),
  level smallint not null default 1 references public.tt_levels(level),
  cash_paise bigint not null default 100000000 check (cash_paise >= 0),
  cumulative_revenue_paise bigint not null default 0 check (cumulative_revenue_paise >= 0),
  cumulative_expense_paise bigint not null default 0 check (cumulative_expense_paise >= 0),
  cumulative_profit_paise bigint not null default 0,
  satisfaction smallint not null default 70 check (satisfaction between 0 and 100),
  efficiency_bp integer not null default 0 check (efficiency_bp between 0 and 10000),
  state_version bigint not null default 0 check (state_version >= 0),
  updated_at timestamptz not null default now(),
  unique (session_id,id),
  unique (session_id,slot)
);
create table public.tt_memberships (
  session_id uuid not null references public.tt_sessions(id),
  user_id uuid not null references auth.users(id),
  role text not null check (role in ('team','admin')),
  company_id uuid,
  primary key (session_id,user_id),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id),
  check ((role='team' and company_id is not null) or (role='admin' and company_id is null)),
  unique (session_id,company_id)
);
create unique index tt_one_admin_per_session on public.tt_memberships(session_id) where role='admin';
create index tt_membership_user on public.tt_memberships(user_id,session_id);

create table public.tt_inventory (
  session_id uuid not null,
  company_id uuid not null,
  product_id text not null references public.tt_products(id),
  quantity integer not null default 0 check (quantity >= 0),
  cost_basis_paise bigint not null default 0 check (cost_basis_paise >= 0),
  pricing_strategy text not null default 'standard' references public.tt_pricing(strategy),
  units_sold bigint not null default 0 check (units_sold >= 0),
  check (quantity <> 0 or cost_basis_paise = 0),
  primary key (session_id,company_id,product_id),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id)
);
create table public.tt_workforce (
  session_id uuid not null,
  company_id uuid not null,
  department text not null check (department in ('production','sales','operations')),
  employee_count smallint not null check (employee_count between 0 and 30),
  primary key (session_id,company_id,department),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id)
);
create table public.tt_production_lines (
  session_id uuid not null,
  company_id uuid not null,
  line_no smallint not null check (line_no between 1 and 4),
  product_id text references public.tt_products(id),
  enabled boolean not null default false,
  inventory_target integer not null default 100 check (inventory_target between 1 and 1000),
  machine_level smallint not null default 1 check (machine_level between 1 and 3),
  batch_product_id text references public.tt_products(id),
  batch_quantity integer,
  batch_cost_paise bigint,
  batch_due_second integer,
  primary key (session_id,company_id,line_no),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id),
  check (not enabled or product_id is not null),
  check ((batch_product_id is null and batch_quantity is null and batch_cost_paise is null and batch_due_second is null)
    or (batch_product_id is not null and batch_quantity is not null and batch_quantity > 0 and batch_cost_paise is not null and batch_cost_paise >= 0 and batch_due_second is not null and batch_due_second > 0))
);
create table public.tt_workstations (
  session_id uuid not null,
  company_id uuid not null,
  department text not null check (department in ('production','sales','operations')),
  level smallint not null default 1 check (level between 1 and 3),
  primary key (session_id,company_id,department),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id)
);
create table public.tt_upgrades (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null,
  company_id uuid not null,
  kind text not null check (kind in ('company','machine','workstation')),
  line_no smallint,
  department text,
  from_level smallint not null check (from_level between 1 and 2),
  to_level smallint not null check (to_level = from_level + 1),
  cost_paise bigint not null check (cost_paise >= 0),
  start_second integer not null check (start_second between 0 and 5400),
  due_second integer not null check (due_second > start_second),
  status text not null default 'pending' check (status in ('pending','completed')),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id),
  foreign key (session_id,company_id,line_no) references public.tt_production_lines(session_id,company_id,line_no),
  foreign key (session_id,company_id,department) references public.tt_workstations(session_id,company_id,department),
  check ((kind='company' and line_no is null and department is null)
    or (kind='machine' and line_no is not null and department is null)
    or (kind='workstation' and line_no is null and department is not null))
);
create unique index tt_one_company_upgrade on public.tt_upgrades(session_id,company_id) where status='pending' and kind='company';
create unique index tt_one_machine_upgrade on public.tt_upgrades(session_id,company_id,line_no) where status='pending' and kind='machine';
create unique index tt_one_workstation_upgrade on public.tt_upgrades(session_id,company_id,department) where status='pending' and kind='workstation';
create index tt_upgrades_company on public.tt_upgrades(session_id,company_id);
create index tt_upgrades_due on public.tt_upgrades(session_id,due_second) where status='pending';

-- Shared randomly generated opportunity schedule is server-only; no future offers exposed.
create table tt_private.npc_schedule (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.tt_sessions(id),
  sequence_no integer not null check (sequence_no > 0),
  due_second integer not null check (due_second between 0 and 5400),
  kind text not null check (kind in ('marketing','research')),
  research_type text,
  product_order text[] not null check (cardinality(product_order)=5),
  check ((kind='marketing' and research_type is null) or
    (kind='research' and research_type is not null and research_type in ('manufacturing_optimization','product_innovation','production_automation'))),
  unique (session_id,id), unique (session_id,sequence_no)
);
create table public.tt_opportunities (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null,
  company_id uuid not null,
  schedule_id uuid not null,
  product_id text not null references public.tt_products(id),
  kind text not null check (kind in ('marketing','research')),
  research_type text,
  cost_paise bigint not null check (cost_paise >= 0),
  offered_second integer not null check (offered_second between 0 and 5400),
  expires_second integer not null check (expires_second > offered_second),
  status text not null default 'offered' check (status in ('offered','accepted','declined','expired')),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id),
  foreign key (session_id,schedule_id) references tt_private.npc_schedule(session_id,id),
  check ((kind='marketing' and research_type is null) or
    (kind='research' and research_type is not null and research_type in ('manufacturing_optimization','product_innovation','production_automation'))),
  unique (session_id,company_id,schedule_id),
  unique (session_id,company_id,id,product_id)
);
create unique index tt_one_open_offer on public.tt_opportunities(session_id,company_id) where status='offered';
create index tt_opportunities_due on public.tt_opportunities(session_id,expires_second) where status='offered';

create table public.tt_marketing (
  session_id uuid not null,
  company_id uuid not null,
  opportunity_id uuid not null,
  product_id text not null references public.tt_products(id),
  start_second integer not null check (start_second between 0 and 5400),
  end_second integer not null check (end_second > start_second),
  demand_percent integer not null default 125 check (demand_percent >= 100),
  primary key (session_id,company_id,opportunity_id),
  foreign key (session_id,company_id,opportunity_id,product_id)
    references public.tt_opportunities(session_id,company_id,id,product_id)
);
create table public.tt_research (
  session_id uuid not null,
  company_id uuid not null,
  product_id text not null references public.tt_products(id),
  research_type text not null check (research_type in ('manufacturing_optimization','product_innovation','production_automation')),
  opportunity_id uuid not null,
  completed_second integer not null check (completed_second between 0 and 5400),
  primary key (session_id,company_id,product_id,research_type),
  unique (session_id,company_id,opportunity_id),
  foreign key (session_id,company_id,opportunity_id,product_id)
    references public.tt_opportunities(session_id,company_id,id,product_id)
);
create table public.tt_loans (
  session_id uuid not null,
  company_id uuid not null,
  principal_paise bigint not null check (principal_paise > 0),
  repayment_paise bigint not null check (repayment_paise >= principal_paise),
  outstanding_paise bigint not null check (outstanding_paise between 0 and repayment_paise),
  issued_second integer not null check (issued_second between 0 and 5099),
  primary key (session_id,company_id),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id)
);

create table public.tt_transactions (
  id bigint generated always as identity primary key,
  session_id uuid not null,
  company_id uuid not null,
  kind text not null check (length(trim(kind)) > 0),
  -- Signed cash/profit deltas recorded separately; loan principal is not profit.
  cash_delta_paise bigint not null,
  profit_delta_paise bigint not null default 0,
  balance_after_paise bigint not null check (balance_after_paise >= 0),
  simulation_second integer not null check (simulation_second between 0 and 5400),
  idempotency_key text not null check (length(trim(idempotency_key)) between 1 and 200),
  description text not null default '',
  created_at timestamptz not null default now(),
  unique (session_id,company_id,idempotency_key),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id)
);
create index tt_transactions_history on public.tt_transactions(session_id,company_id,id desc);

-- Future scenario definitions and effect formulas stay outside the browser API.
create table tt_private.market_templates (
  id text primary key,
  title text not null,
  description text not null,
  default_choice smallint not null check (default_choice between 1 and 3)
);
create table tt_private.market_template_options (
  template_id text not null references tt_private.market_templates(id),
  choice_no smallint not null check (choice_no between 1 and 3),
  label text not null,
  description text not null,
  effect_spec jsonb not null check (jsonb_typeof(effect_spec)='object'),
  primary key (template_id,choice_no)
);
-- Only triggered announcements and their visible choices live in public.
create table public.tt_market_events (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.tt_sessions(id),
  template_id text not null references tt_private.market_templates(id),
  title text not null,
  description text not null,
  start_second integer not null check (start_second between 0 and 5340),
  deadline_second integer not null check (deadline_second=start_second+60),
  status text not null default 'open' check (status in ('open','resolved')),
  unique (session_id,id),
  unique (session_id,template_id)
);
create unique index tt_one_open_market on public.tt_market_events(session_id) where status='open';
create table public.tt_market_options (
  session_id uuid not null,
  event_id uuid not null,
  choice_no smallint not null check (choice_no between 1 and 3),
  label text not null,
  description text not null,
  primary key (session_id,event_id,choice_no),
  foreign key (session_id,event_id) references public.tt_market_events(session_id,id)
);
create table public.tt_market_decisions (
  session_id uuid not null,
  company_id uuid not null,
  event_id uuid not null,
  choice_no smallint not null,
  submitted_second integer not null check (submitted_second between 0 and 5400),
  timed_out boolean not null default false,
  resolved_second integer check (resolved_second between 0 and 5400 and resolved_second >= submitted_second),
  outcome jsonb check (outcome is null or jsonb_typeof(outcome)='object'),
  primary key (session_id,company_id,event_id),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id),
  foreign key (session_id,event_id,choice_no) references public.tt_market_options(session_id,event_id,choice_no)
);
create index tt_market_decisions_event on public.tt_market_decisions(session_id,event_id);
create table public.tt_results (
  session_id uuid not null,
  company_id uuid not null,
  display_name text not null,
  net_worth_paise bigint not null,
  profit_paise bigint not null,
  satisfaction smallint not null check (satisfaction between 0 and 100),
  efficiency_bp integer not null check (efficiency_bp between 0 and 10000),
  score_bp integer not null check (score_bp between 0 and 10000),
  rank smallint not null check (rank between 1 and 15),
  finalized_at timestamptz not null default now(),
  primary key (session_id,company_id),
  unique (session_id,rank),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id)
);

-- Server-only operational state: request retries, scheduled tick identity, admin audit.
create table tt_private.action_receipts (
  session_id uuid not null,
  company_id uuid not null,
  request_id uuid not null,
  action_name text not null,
  request_body jsonb not null,
  response_body jsonb not null,
  created_at timestamptz not null default now(),
  primary key (session_id,company_id,request_id),
  foreign key (session_id,company_id) references public.tt_companies(session_id,id)
);
create table tt_private.tick_runs (
  session_id uuid not null references public.tt_sessions(id),
  tick_no integer not null check (tick_no between 1 and 180),
  processed_at timestamptz not null default now(),
  primary key (session_id,tick_no)
);
create table tt_private.admin_audit (
  id bigint generated always as identity primary key,
  session_id uuid not null references public.tt_sessions(id),
  actor_id uuid not null references auth.users(id),
  request_id uuid not null,
  action_name text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (session_id,request_id)
);

-- Membership-derived authorization. Definer helpers are deliberately in a non-API schema.
-- Qualified names + empty search_path; no caller-supplied identity or role.
create function tt_private.is_member(p_session uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.tt_memberships m
    where m.session_id=p_session and m.user_id=(select auth.uid()));
$$;
create function tt_private.is_admin(p_session uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.tt_memberships m
    where m.session_id=p_session and m.user_id=(select auth.uid()) and m.role='admin');
$$;
create function tt_private.can_read_company(p_session uuid,p_company uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.tt_memberships m
    where m.session_id=p_session and m.user_id=(select auth.uid())
      and (m.role='admin' or m.company_id=p_company));
$$;
create function tt_private.has_membership() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.tt_memberships m where m.user_id=(select auth.uid()));
$$;
create function tt_private.results_visible(p_session uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select tt_private.is_admin(p_session) or
    (tt_private.is_member(p_session) and exists(select 1 from public.tt_sessions s
      where s.id=p_session and s.status='results_published'));
$$;

revoke all on all functions in schema tt_private from public, anon, authenticated;
grant execute on function tt_private.is_member(uuid), tt_private.is_admin(uuid),
  tt_private.can_read_company(uuid,uuid), tt_private.has_membership(),
  tt_private.results_visible(uuid) to authenticated;

-- Explicit grants, even on projects where automatic API access is disabled.
-- No client-facing mutation policy or privilege, including administrator JWTs.
do $$
declare t text;
begin
  foreach t in array array['tt_rules','tt_levels','tt_products','tt_pricing','tt_sessions',
    'tt_companies','tt_memberships','tt_inventory','tt_workforce','tt_production_lines','tt_workstations',
    'tt_upgrades','tt_opportunities','tt_marketing','tt_research','tt_loans','tt_transactions',
    'tt_market_events','tt_market_options','tt_market_decisions','tt_results']
  loop
    execute format('alter table public.%I enable row level security',t);
    execute format('revoke all on table public.%I from public, anon, authenticated',t);
    execute format('grant select on table public.%I to authenticated',t);
  end loop;
  foreach t in array array['tt_rules','tt_levels','tt_products','tt_pricing']
  loop
    execute format('create policy read_catalogue on public.%I for select to authenticated using ((select tt_private.has_membership()))',t);
  end loop;
  foreach t in array array['tt_companies','tt_inventory','tt_workforce','tt_production_lines','tt_workstations',
    'tt_upgrades','tt_opportunities','tt_marketing','tt_research','tt_loans','tt_transactions','tt_market_decisions']
  loop
    if t='tt_companies' then
      execute format('create policy read_company on public.%I for select to authenticated using (tt_private.can_read_company(session_id,id))',t);
    else
      execute format('create policy read_company on public.%I for select to authenticated using (tt_private.can_read_company(session_id,company_id))',t);
    end if;
  end loop;
  foreach t in array array['tt_market_events','tt_market_options']
  loop
    execute format('create policy read_announcement on public.%I for select to authenticated using (tt_private.is_member(session_id))',t);
  end loop;
end $$;
create policy read_session on public.tt_sessions for select to authenticated using (tt_private.is_member(id));
create policy read_membership on public.tt_memberships for select to authenticated
  using (user_id=(select auth.uid()) or tt_private.is_admin(session_id));
create policy read_results on public.tt_results for select to authenticated
  using (tt_private.results_visible(session_id));

-- All internal tables are inaccessible to clients; RLS provides another barrier.
do $$
declare t text;
begin
  foreach t in array array['schema_version','npc_schedule','market_templates','market_template_options','action_receipts','tick_runs','admin_audit']
  loop
    execute format('alter table tt_private.%I enable row level security',t);
    execute format('revoke all on table tt_private.%I from public, anon, authenticated',t);
  end loop;
end $$;
revoke all on all sequences in schema tt_private from public, anon, authenticated;
revoke all on sequence public.tt_transactions_id_seq from public, anon, authenticated;

-- One deliberately public read-only health RPC returns ONLY the migration number.
-- It is the only anonymous access introduced by this module.
create function public.tt_schema_version() returns integer
language sql stable security definer set search_path = '' as $$
  select version from tt_private.schema_version where singleton;
$$;
revoke all on function public.tt_schema_version() from public, anon, authenticated;
grant execute on function public.tt_schema_version() to anon, authenticated;
commit;
