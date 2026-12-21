-- Run as postgres directly after provisioning, before gameplay. All rows should PASS.
with live as (
  select id,status,processed_tick,elapsed_at_anchor_seconds,clock_anchor_at
  from public.tt_sessions where status in ('waiting','running','paused','market_event')
), companies as (
  select c.* from public.tt_companies c join live l on l.id=c.session_id
), members as (
  select m.* from public.tt_memberships m join live l on l.id=m.session_id
), checks as (
  select '01 Exactly one waiting session; clock not started' as check_name,
    count(*)=1 and bool_and(status='waiting' and processed_tick=0 and elapsed_at_anchor_seconds=0 and clock_anchor_at is null) as ok from live
  union all select '02 Exactly 15 companies; unnamed; initial balance, level and profit correct',
    count(*)=15 and bool_and(name is null and level=1 and cash_paise=100000000 and satisfaction=70 and cumulative_profit_paise=0
      and cumulative_revenue_paise=0 and cumulative_expense_paise=0) from companies
  union all select '03 Exactly 16 mapped distinct users; one admin and 15 teams',
    count(*)=16 and count(distinct user_id)=16 and count(*) filter(where role='admin' and company_id is null)=1
      and count(distinct company_id) filter(where role='team')=15 from members
  union all select '04 All mapped Auth accounts confirmed',
    count(*)=16 and bool_and(u.email_confirmed_at is not null and u.deleted_at is null and not coalesce(u.is_anonymous,false))
    from members m join auth.users u on u.id=m.user_id
  union all select '05 Each company has workforce 5/3/2',
    count(*)=15 and bool_and(n=3 and prod=5 and sales=3 and ops=2)
    from (select c.id,count(w.department) n,
      sum(w.employee_count) filter(where w.department='production') prod,
      sum(w.employee_count) filter(where w.department='sales') sales,
      sum(w.employee_count) filter(where w.department='operations') ops
      from companies c left join public.tt_workforce w on w.company_id=c.id and w.session_id=c.session_id group by c.id) x
  union all select '06 Each company has five empty catalogue inventory rows',
    count(*)=15 and bool_and(n=5 and empty_ok)
    from (select c.id,count(i.product_id) n,bool_and(i.quantity=0 and i.cost_basis_paise=0 and i.pricing_strategy='standard' and i.units_sold=0) empty_ok
      from companies c left join public.tt_inventory i on i.company_id=c.id and i.session_id=c.session_id group by c.id) x
  union all select '07 Each company has two inactive level-one production lines',
    count(*)=15 and bool_and(n=2 and line_ok)
    from (select c.id,count(p.line_no) n,bool_and(p.line_no in (1,2) and not p.enabled and p.machine_level=1 and p.batch_product_id is null) line_ok
      from companies c left join public.tt_production_lines p on p.company_id=c.id and p.session_id=c.session_id group by c.id) x
  union all select '08 Each company has three level-one workstations',
    count(*)=15 and bool_and(n=3 and level_ok)
    from (select c.id,count(w.department) n,bool_and(w.level=1) level_ok
      from companies c left join public.tt_workstations w on w.company_id=c.id and w.session_id=c.session_id group by c.id) x
  union all select '09 Each company has one opening-capital ledger record, not profit',
    count(*)=15 and bool_and(n=1 and capital_ok)
    from (select c.id,count(t.id) n,bool_and(t.kind='opening_capital' and t.cash_delta_paise=100000000 and t.profit_delta_paise=0
      and t.balance_after_paise=100000000 and t.simulation_second=0) capital_ok
      from companies c left join public.tt_transactions t on t.company_id=c.id and t.session_id=c.session_id group by c.id) x
  union all select '10 No market events, loans, opportunities or results yet',
    not exists(select 1 from public.tt_market_events e join live l on l.id=e.session_id)
    and not exists(select 1 from public.tt_loans e join live l on l.id=e.session_id)
    and not exists(select 1 from public.tt_opportunities e join live l on l.id=e.session_id)
    and not exists(select 1 from public.tt_results e join live l on l.id=e.session_id)
)
select check_name,case when ok then 'PASS' else 'FAIL' end as result from checks order by check_name;
