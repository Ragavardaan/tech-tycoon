-- Read-only catalog and data checks. Safe to rerun. Run as postgres in SQL Editor.
-- Every row must report PASS. Does not simulate signed-in team isolation yet.
with expected_public(name) as (
  select unnest(array['tt_rules','tt_levels','tt_products','tt_pricing','tt_sessions',
    'tt_companies','tt_memberships','tt_inventory','tt_workforce','tt_production_lines','tt_workstations',
    'tt_upgrades','tt_opportunities','tt_marketing','tt_research','tt_loans','tt_transactions',
    'tt_market_events','tt_market_options','tt_market_decisions','tt_results'])
), expected_private(name) as (
  select unnest(array['schema_version','npc_schedule','market_templates','market_template_options',
    'action_receipts','tick_runs','admin_audit'])
), public_tables as (
  select e.name, c.oid, c.relrowsecurity from expected_public e
  left join pg_namespace n on n.nspname='public'
  left join pg_class c on c.relnamespace=n.oid and c.relname=e.name and c.relkind='r'
), private_tables as (
  select e.name, c.oid, c.relrowsecurity from expected_private e
  left join pg_namespace n on n.nspname='tt_private'
  left join pg_class c on c.relnamespace=n.oid and c.relname=e.name and c.relkind='r'
), checks as (
  select '01 Schema version' as check_name, public.tt_schema_version()=3 as ok
  union all select '02 All 21 public tables exist and RLS enabled', count(oid)=21 and bool_and(relrowsecurity) from public_tables
  union all select '03 All 7 private tables exist and RLS enabled', count(oid)=7 and bool_and(relrowsecurity) from private_tables
  union all select '04 Authenticated SELECT granted on public game tables', count(oid)=21 and bool_and(has_table_privilege('authenticated',oid,'SELECT')) from public_tables
  union all select '05 No anonymous public table privileges', count(oid)=21 and bool_and(not has_table_privilege('anon',oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')) from public_tables
  union all select '06 No authenticated public table writes', count(oid)=21 and bool_and(not has_table_privilege('authenticated',oid,'INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')) from public_tables
  union all select '07 No private table access for browser roles', count(oid)=7 and bool_and(
    not has_table_privilege('anon',oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
    and not has_table_privilege('authenticated',oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')) from private_tables
  union all select '08 Exactly one SELECT-only authenticated policy per public game table',
    count(*)=21 and count(distinct p.tablename)=21 and bool_and(p.cmd='SELECT' and p.roles::text='{authenticated}')
    from pg_policies p join expected_public e on e.name=p.tablename where p.schemaname='public'
  union all select '09 No private table policies', not exists(select 1 from pg_policies where schemaname='tt_private')
  union all select '10 Unauthenticated health RPC allowed, private helpers denied',
    has_function_privilege('anon','public.tt_schema_version()','EXECUTE')
    and not has_function_privilege('anon','tt_private.is_member(uuid)','EXECUTE')
    and not has_function_privilege('anon','tt_private.is_admin(uuid)','EXECUTE')
    and not has_function_privilege('anon','tt_private.can_read_company(uuid,uuid)','EXECUTE')
  union all select '11 Rules match approved baseline', count(*)=1 and bool_and(
    team_limit=15 and duration_seconds=5400 and tick_seconds=30 and month_seconds=300
    and starting_cash_paise=100000000 and starting_production=5 and starting_sales=3 and starting_operations=2
    and market_decision_seconds=60 and npc_offer_seconds=120 and npc_interval_min_seconds=360 and npc_interval_max_seconds=480
    and loan_amount_paise=20000000 and loan_repayment_paise=22000000 and loan_cash_threshold_paise=10000000 and loan_cutoff_seconds=300
    and net_worth_weight=50 and profit_weight=25 and satisfaction_weight=15 and efficiency_weight=10)
    from public.tt_rules
  union all select '12 Product catalogue matches Module 2',
    count(*)=5 and bool_and(case id
      when 'earbuds' then (unlock_level,cost_paise,price_paise,batch,duration_seconds,demand_per_tick,marketing_cost_paise,research_cost_paise)=(1,60000,100000,60,30,30,1000000,3500000)
      when 'smartwatch' then (unlock_level,cost_paise,price_paise,batch,duration_seconds,demand_per_tick,marketing_cost_paise,research_cost_paise)=(1,140000,220000,30,60,15,1500000,4500000)
      when 'smartphone' then (unlock_level,cost_paise,price_paise,batch,duration_seconds,demand_per_tick,marketing_cost_paise,research_cost_paise)=(1,600000,900000,10,60,5,2000000,6000000)
      when 'tablet' then (unlock_level,cost_paise,price_paise,batch,duration_seconds,demand_per_tick,marketing_cost_paise,research_cost_paise)=(2,900000,1350000,6,90,3,2500000,8000000)
      when 'laptop' then (unlock_level,cost_paise,price_paise,batch,duration_seconds,demand_per_tick,marketing_cost_paise,research_cost_paise)=(3,1800000,2600000,4,90,2,3000000,10000000)
      else false end) from public.tt_products
  union all select '13 Three company levels match Module 2', count(*)=3 and bool_and(case level
    when 1 then (upgrade_cost_paise,construction_seconds,employee_limit,production_lines,warehouse_capacity)=(0,0,14,2,300)
    when 2 then (upgrade_cost_paise,construction_seconds,employee_limit,production_lines,warehouse_capacity)=(25000000,180,22,3,600)
    when 3 then (upgrade_cost_paise,construction_seconds,employee_limit,production_lines,warehouse_capacity)=(50000000,300,30,4,1000)
    else false end) from public.tt_levels
  union all select '14 Pricing strategies match Module 2', count(*)=3 and bool_and(case strategy
    when 'budget' then price_percent=90 and demand_percent=130
    when 'standard' then price_percent=100 and demand_percent=100
    when 'premium' then price_percent=115 and demand_percent=70 else false end) from public.tt_pricing
  union all select '15 No competitions or accounts provisioned yet',
    not exists(select 1 from public.tt_sessions) and not exists(select 1 from public.tt_memberships)
)
select check_name, case when ok then 'PASS' else 'FAIL' end as result from checks order by check_name;
