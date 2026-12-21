-- Module 4 revision. Apply once after verified Module 3, before provisioning.
begin;
alter table public.tt_companies alter column name drop not null;
-- The existing check allows NULL, representing an unnamed company.
alter table public.tt_companies add constraint tt_company_registered_name
  check (name is null or (name=trim(name) and char_length(name) between 2 and 40 and name !~ '[[:cntrl:]]'));
create unique index tt_unique_company_name_per_session
  on public.tt_companies(session_id,lower(name)) where name is not null;
alter table public.tt_sessions add column reset_from_session_id uuid unique references public.tt_sessions(id);
alter table public.tt_sessions add constraint tt_reset_not_self check (reset_from_session_id is distinct from id);

-- Trusted initializer shared by dashboard provisioning and the guarded reset RPC.
-- No browser EXECUTE privilege. Caller must hold provisioning advisory lock.
create function tt_private.create_waiting_session(
  p_admin uuid, p_teams uuid[], p_name text, p_parent uuid
) returns uuid language plpgsql set search_path='' as $$
declare
  v_session uuid;
  v_company uuid;
  v_slot integer;
  v_rules public.tt_rules%rowtype;
  v_level public.tt_levels%rowtype;
begin
  if p_admin is null or cardinality(p_teams) is distinct from 15
    or exists(select 1 from unnest(p_teams) as u(id) where u.id is null or u.id=p_admin)
    or (select count(distinct u.id) from unnest(p_teams) as u(id))<>15 then
    raise exception 'Exactly 15 distinct teams and one admin required';
  end if;
  if (select count(*) from auth.users u where u.id=any(array_prepend(p_admin,p_teams))
      and u.email_confirmed_at is not null and u.deleted_at is null and not coalesce(u.is_anonymous,false))<>16 then
    raise exception 'All 16 Auth accounts must exist and be confirmed';
  end if;
  if exists(select 1 from public.tt_sessions s where s.status in ('waiting','running','paused','market_event')) then
    raise exception 'A live competition already exists';
  end if;
  select * into strict v_rules from public.tt_rules r where r.singleton;
  select * into strict v_level from public.tt_levels l where l.level=1;
  insert into public.tt_sessions(name,reset_from_session_id) values(p_name,p_parent) returning id into v_session;
  insert into public.tt_memberships(session_id,user_id,role,company_id) values(v_session,p_admin,'admin',null);
  for v_slot in 1..15 loop
    insert into public.tt_companies(session_id,slot,name,level,cash_paise,satisfaction)
      values(v_session,v_slot,null,1,v_rules.starting_cash_paise,v_rules.starting_satisfaction) returning id into v_company;
    insert into public.tt_memberships(session_id,user_id,role,company_id)
      values(v_session,p_teams[v_slot],'team',v_company);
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
  end loop;
  return v_session;
end $$;
revoke all on function tt_private.create_waiting_session(uuid,uuid[],text,uuid) from public,anon,authenticated;

-- A signed-in team sets only its own name, once, while the session is waiting.
-- Session row lock coordinates with future game start/tick functions.
create function public.tt_register_company_name(p_session_id uuid,p_name text)
returns text language plpgsql security definer set search_path='' as $$
declare
  v_company uuid;
  v_status text;
  v_current text;
  v_name text := trim(p_name);
begin
  if auth.uid() is null then raise exception 'Sign-in required' using errcode='42501'; end if;
  select m.company_id into v_company from public.tt_memberships m
    where m.session_id=p_session_id and m.user_id=auth.uid() and m.role='team';
  if v_company is null then raise exception 'Team membership required' using errcode='42501'; end if;
  select s.status into v_status from public.tt_sessions s where s.id=p_session_id for update;
  if v_status is distinct from 'waiting' then raise exception 'Registration is closed'; end if;
  if v_name is null or char_length(v_name) not between 2 and 40 or v_name ~ '[[:cntrl:]]' then
    raise exception 'Company name must contain 2 to 40 characters without control characters';
  end if;
  select c.name into v_current from public.tt_companies c where c.session_id=p_session_id and c.id=v_company for update;
  if not found then raise exception 'Company assignment unavailable'; end if;
  if v_current is not null then
    if v_current=v_name then return v_current; end if;
    raise exception 'Company name already registered';
  end if;
  begin
    update public.tt_companies c set name=v_name,updated_at=now(),state_version=c.state_version+1
      where c.id=v_company and c.session_id=p_session_id;
  exception when unique_violation then
    raise exception 'Company name already taken';
  end;
  return v_name;
end $$;
revoke all on function public.tt_register_company_name(uuid,text) from public,anon,authenticated;
grant execute on function public.tt_register_company_name(uuid,text) to authenticated;

-- Reset is a fresh SESSION, not deletion / overwriting. Published history stays intact.
-- Retry with same source returns existing child without making another session.
create function public.tt_reset_competition(p_session_id uuid)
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
  if (select count(*) from public.tt_results r where r.session_id=p_session_id)<>15 then
    raise exception 'All 15 final results must be present';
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
revoke all on function public.tt_reset_competition(uuid) from public,anon,authenticated;
grant execute on function public.tt_reset_competition(uuid) to authenticated;

update tt_private.schema_version set version=4 where singleton;
commit;
