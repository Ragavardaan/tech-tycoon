-- DEVELOPMENT ONLY: entire test is rolled back. Run as postgres on the initial unnamed waiting session.
begin;
do $$
declare s uuid;
begin
  select id into strict s from public.tt_sessions where status='waiting';
  if (select count(*) from public.tt_companies where session_id=s and name is null)<>15
     or exists(select 1 from public.tt_results where session_id=s) then
    raise exception 'Run before registering names; waiting session must have 15 unnamed companies and no results';
  end if;
  if has_function_privilege('anon','public.tt_register_company_name(uuid,text)','execute')
     or has_function_privilege('anon','public.tt_reset_competition(uuid)','execute')
     or has_function_privilege('authenticated','tt_private.create_waiting_session(uuid,uuid[],text,uuid)','execute') then
    raise exception 'FAIL: unexpected EXECUTE access';
  end if;
  perform set_config('tt.test.session',s::text,true);
  perform set_config('tt.test.team1',(select m.user_id::text from public.tt_memberships m join public.tt_companies c
    on c.id=m.company_id and c.session_id=m.session_id where m.session_id=s and c.slot=1),true);
  perform set_config('tt.test.team2',(select m.user_id::text from public.tt_memberships m join public.tt_companies c
    on c.id=m.company_id and c.session_id=m.session_id where m.session_id=s and c.slot=2),true);
  perform set_config('tt.test.admin',(select m.user_id::text from public.tt_memberships m where m.session_id=s and m.role='admin'),true);
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team1'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team1'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  if public.tt_register_company_name(s,'Reset Test Alpha') is distinct from 'Reset Test Alpha' then
    raise exception 'FAIL: registration';
  end if;
  if public.tt_register_company_name(s,'Reset Test Alpha') is distinct from 'Reset Test Alpha' then
    raise exception 'FAIL: identical retry';
  end if;
  begin
    perform public.tt_register_company_name(s,'Different Name');
    raise exception 'FAIL: name change allowed';
  exception when raise_exception then
    if sqlerrm <> 'Company name already registered' then raise; end if;
  end;
  begin
    perform public.tt_reset_competition(s);
    raise exception 'FAIL: team reset allowed';
  exception when insufficient_privilege then null;
  end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team2'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team2'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  begin
    perform public.tt_register_company_name(s,'reset test alpha');
    raise exception 'FAIL: duplicate accepted';
  exception when raise_exception then
    if sqlerrm <> 'Company name already taken' then raise; end if;
  end;
  if public.tt_register_company_name(s,'Reset Test Beta') is distinct from 'Reset Test Beta' then
    raise exception 'FAIL: second team registration';
  end if;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.admin'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.admin'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  begin
    perform public.tt_reset_competition(s);
    raise exception 'FAIL: premature reset allowed';
  exception when raise_exception then
    if sqlerrm <> 'Publish final results before resetting' then raise; end if;
  end;
  begin
    perform public.tt_register_company_name(s,'Admin Company');
    raise exception 'FAIL: admin registration allowed';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
-- Create snapshot fixtures, then simulate a published competition, exclusively inside transaction.
update public.tt_companies set name='Reset Test '||slot::text
where session_id=current_setting('tt.test.session')::uuid and name is null;
insert into public.tt_results(session_id,company_id,display_name,net_worth_paise,profit_paise,satisfaction,efficiency_bp,score_bp,rank)
select session_id,id,name,cash_paise,0,70,0,0,slot from public.tt_companies where session_id=current_setting('tt.test.session')::uuid;
update public.tt_sessions set status='results_published',finished_at=now(),published_at=now()
where id=current_setting('tt.test.session')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.admin'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.admin'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; child uuid;
begin
  child:=public.tt_reset_competition(s);
  if public.tt_reset_competition(s) is distinct from child then raise exception 'FAIL: reset retry created different session'; end if;
  if (select count(*) from public.tt_companies where session_id=child and name is null and cash_paise=100000000 and level=1)<>15
    or (select count(*) from public.tt_memberships where session_id=child)<>16
    or (select count(*) from public.tt_inventory where session_id=child and quantity=0)<>75
    or (select count(*) from public.tt_production_lines where session_id=child and not enabled)<>30
    or (select coalesce(sum(employee_count),0) from public.tt_workforce where session_id=child)<>150
    or exists(select 1 from public.tt_results where session_id=child)
    or (select count(*) from public.tt_results where session_id=s)<>15
    or not exists(select 1 from public.tt_sessions where id=child and status='waiting' and reset_from_session_id=s and processed_tick=0)
    or exists(select 1 from public.tt_memberships old_m where old_m.session_id=s and not exists(
       select 1 from public.tt_memberships new_m where new_m.session_id=child and new_m.user_id=old_m.user_id and new_m.role=old_m.role))
    or exists(select 1 from public.tt_memberships old_m
      join public.tt_companies old_c on old_c.id=old_m.company_id and old_c.session_id=s
      where old_m.session_id=s and old_m.role='team' and not exists (
        select 1 from public.tt_memberships new_m join public.tt_companies new_c
          on new_c.session_id=child and new_c.id=new_m.company_id
        where new_m.session_id=child and new_m.user_id=old_m.user_id and new_c.slot=old_c.slot))
    then raise exception 'FAIL: reset state, archive or memberships incorrect'; end if;
  perform set_config('tt.test.child',child::text,true);
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team1'),true),
  set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team1'),'role','authenticated')::text,true);
do $$
declare child uuid:=current_setting('tt.test.child')::uuid;
begin
  if (select count(*) from public.tt_companies where session_id=child and slot=1 and name is null)<>1
    or (select count(*) from public.tt_companies where session_id=child)<>1 then
    raise exception 'FAIL: new session team isolation';
  end if;
  if public.tt_register_company_name(child,'Fresh Company') is distinct from 'Fresh Company' then
    raise exception 'FAIL: new session registration';
  end if;
end $$;
reset role;
rollback;
select 'PASS: username accounts reused, protected registration and reset, archived results retained; test rolled back' as result;
