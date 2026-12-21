-- Supabase SQL Editor, postgres. Run full script once on the waiting development session.
-- Simulates the database request role/JWT sub of the actual mapped users;
-- not a substitute for real browser login. Temporary result fixtures are rolled back.
begin;
do $$
declare
  v_session uuid;
begin
  select id into strict v_session from public.tt_sessions where status='waiting';
  if exists(select 1 from public.tt_results where session_id=v_session) then
    raise exception 'Stop: this check needs a waiting session with no results';
  end if;
  if (select count(*) from public.tt_memberships where session_id=v_session)<>16 then
    raise exception 'Provision all 16 accounts first';
  end if;
  perform set_config('tt.test.session',v_session::text,true);
  perform set_config('tt.test.team1',(select m.user_id::text from public.tt_memberships m join public.tt_companies c
    on c.session_id=m.session_id and c.id=m.company_id where m.session_id=v_session and c.slot=1),true);
  perform set_config('tt.test.team2',(select m.user_id::text from public.tt_memberships m join public.tt_companies c
    on c.session_id=m.session_id and c.id=m.company_id where m.session_id=v_session and c.slot=2),true);
  perform set_config('tt.test.admin',(select user_id::text from public.tt_memberships where session_id=v_session and role='admin'),true);
  perform set_config('tt.test.company1',(select id::text from public.tt_companies where session_id=v_session and slot=1),true);
  perform set_config('tt.test.company2',(select id::text from public.tt_companies where session_id=v_session and slot=2),true);
  insert into public.tt_results(session_id,company_id,display_name,net_worth_paise,profit_paise,satisfaction,efficiency_bp,score_bp,rank)
    select session_id,id,coalesce(name,'Company '||slot::text),cash_paise,0,70,0,0,slot from public.tt_companies where session_id=v_session;
end $$;
set local role authenticated;
-- Set both old and new claim locations so auth.uid() resolves consistently.
select set_config('request.jwt.claim.sub',current_setting('tt.test.team1'),true),
       set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team1'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; c uuid:=current_setting('tt.test.company1')::uuid;
begin
  if (select count(*) from public.tt_companies where session_id=s)<>1
    or not exists(select 1 from public.tt_companies where session_id=s and id=c)
    or exists(select 1 from public.tt_companies where session_id=s and id=current_setting('tt.test.company2')::uuid)
    or (select count(*) from public.tt_memberships where session_id=s)<>1
    or (select count(*) from public.tt_inventory where session_id=s)<>5
    or exists(select 1 from public.tt_inventory where session_id=s and company_id<>c)
    or (select count(*) from public.tt_workforce where session_id=s)<>3
    or (select count(*) from public.tt_transactions where session_id=s)<>1
    or exists(select 1 from public.tt_results where session_id=s) then
    raise exception 'FAIL: Team 01 isolation or unpublished result protection';
  end if;
  begin
    update public.tt_memberships set role='admin',company_id=null where session_id=s and user_id=auth.uid();
    raise exception 'FAIL: role escalation permitted';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.tt_companies set cash_paise=1 where session_id=s and id=c;
    raise exception 'FAIL: team direct write permitted';
  exception when insufficient_privilege then null;
  end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team2'),true),
       set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team2'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid; c uuid:=current_setting('tt.test.company2')::uuid;
begin
  if (select count(*) from public.tt_companies where session_id=s)<>1
    or not exists(select 1 from public.tt_companies where session_id=s and id=c)
    or exists(select 1 from public.tt_companies where session_id=s and id=current_setting('tt.test.company1')::uuid)
    or (select count(*) from public.tt_memberships where session_id=s)<>1
    or (select count(*) from public.tt_inventory where session_id=s)<>5
    or exists(select 1 from public.tt_results where session_id=s) then
    raise exception 'FAIL: Team 02 isolation';
  end if;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.admin'),true),
       set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.admin'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  if (select count(*) from public.tt_companies where session_id=s)<>15
    or (select count(*) from public.tt_memberships where session_id=s)<>16
    or (select count(*) from public.tt_results where session_id=s)<>15 then
    raise exception 'FAIL: admin read access';
  end if;
  begin
    update public.tt_companies set cash_paise=1 where session_id=s;
    raise exception 'FAIL: admin direct write permitted';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
-- Simulate explicit publication, only inside this uncommitted test transaction.
update public.tt_sessions set status='results_published',finished_at=now(),published_at=now()
where id=current_setting('tt.test.session')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team1'),true),
       set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team1'),'role','authenticated')::text,true);
do $$
declare s uuid:=current_setting('tt.test.session')::uuid;
begin
  if (select count(*) from public.tt_results where session_id=s)<>15
    or (select count(*) from public.tt_companies where session_id=s)<>1 then
    raise exception 'FAIL: published results visibility or company confidentiality';
  end if;
end $$;
reset role;
rollback;
select 'PASS: teams isolated, admin read-only, results hidden until publication; fixtures rolled back' as result;
