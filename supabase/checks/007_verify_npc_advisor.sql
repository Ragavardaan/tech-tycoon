-- Run entire file as postgres. Rollback-only fixtures, no scheduler startup.
begin;
do $$
declare sid uuid; u1 uuid; u2 uuid; c1 uuid; c2 uuid; q tt_private.npc_schedule%rowtype;
begin
  if public.tt_schema_version()<>7 then raise exception 'Schema 7 required'; end if;
  if tt_private.rehearsal_cron_active() then raise exception 'Deactivate Cron first'; end if;
  select id into strict sid from public.tt_sessions where status='waiting' and processed_tick=0 and elapsed_at_anchor_seconds=0;
  if exists(select 1 from tt_private.npc_schedule where session_id=sid)
     or exists(select 1 from tt_private.tick_runs where session_id=sid)
     or exists(select 1 from tt_private.action_receipts where session_id=sid) then raise exception 'Fresh waiting session required'; end if;
  if has_table_privilege('authenticated','tt_private.npc_schedule','SELECT')
    or has_table_privilege('authenticated','public.tt_opportunities','UPDATE')
    or has_function_privilege('authenticated','tt_private.npc_tick(uuid,integer,boolean)','execute')
    or has_function_privilege('anon','public.tt_business_action(uuid,uuid,text,jsonb)','execute') then raise exception 'FAIL: advisor privileges'; end if;
  select id into strict c1 from public.tt_companies where session_id=sid and slot=1;
  select id into strict c2 from public.tt_companies where session_id=sid and slot=2;
  select user_id into strict u1 from public.tt_memberships where session_id=sid and company_id=c1;
  select user_id into strict u2 from public.tt_memberships where session_id=sid and company_id=c2;
  perform set_config('tt.test.session',sid::text,true);
  perform set_config('tt.test.team',u1::text,true);perform set_config('tt.test.team2',u2::text,true);
  perform set_config('tt.test.c1',c1::text,true);perform set_config('tt.test.c2',c2::text,true);
  perform tt_private.npc_enqueue(sid,1,0);
  select * into strict q from tt_private.npc_schedule where session_id=sid;
  if q.due_second not between 360 and 480 or q.due_second%30<>0 or
     (select count(distinct p) from unnest(q.product_order) as t(p))<>5 then raise exception 'FAIL: randomized schedule'; end if;
  -- Deterministic fixture: locked products lead the shared order.
  update tt_private.npc_schedule set due_second=360,kind='marketing',research_type=null,
    product_order=array['laptop','tablet','earbuds','smartwatch','smartphone'] where id=q.id;
  update public.tt_companies set name='M9 SQL Test '||slot where session_id=sid;
  update public.tt_sessions set status='running',started_at=clock_timestamp(),clock_anchor_at=clock_timestamp(),
    elapsed_at_anchor_seconds=330 where id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if exists(select 1 from public.tt_opportunities where session_id=sid) then raise exception 'FAIL: early offer'; end if;
  update public.tt_sessions set elapsed_at_anchor_seconds=360,clock_anchor_at=clock_timestamp() where id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if (select count(*) from public.tt_opportunities where session_id=sid and product_id='earbuds' and kind='marketing'
      and cost_paise=1000000 and offered_second=360 and expires_second=480 and status='offered')<>15 then
    raise exception 'FAIL: equivalent offers, cost, unlock or expiry';
  end if;
  perform set_config('tt.test.foreign',(select id::text from public.tt_opportunities where session_id=sid and company_id=c2),true);
  perform set_config('tt.test.own',(select id::text from public.tt_opportunities where session_id=sid and company_id=c1),true);
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; req uuid:=gen_random_uuid(); b jsonb;
  j jsonb; x jsonb; y jsonb; before_cash bigint;
begin
  j:=public.tt_engine_snapshot(sid);
  if j->'advisorOffer'->>'id' is distinct from current_setting('tt.test.own')
    or (select count(*) from public.tt_opportunities where session_id=sid)<>1 then raise exception 'FAIL: team isolation'; end if;
  before_cash:=(j->'companies'->0->>'cash')::bigint;
  begin
    perform public.tt_business_action(sid,gen_random_uuid(),'accept_offer',jsonb_build_object('offer',current_setting('tt.test.foreign')));
    raise exception 'FAIL: foreign offer accepted';
  exception when raise_exception then if sqlerrm<>'Offer is unavailable or expired' then raise; end if; end;
  b:=jsonb_build_object('offer',current_setting('tt.test.own'));
  x:=public.tt_business_action(sid,req,'accept_offer',b);
  y:=public.tt_business_action(sid,req,'accept_offer',b);
  if x<>y or (x->>'cash')::bigint<>before_cash-1000000 then raise exception 'FAIL: charge or retry'; end if;
  if (select count(*) from public.tt_marketing where session_id=sid and product_id='earbuds' and demand_percent=125
    and start_second=390 and end_second=630)<>1 then raise exception 'FAIL: campaign duration'; end if;
  begin
    perform public.tt_business_action(sid,gen_random_uuid(),'accept_offer',b);
    raise exception 'FAIL: double acceptance';
  exception when raise_exception then if sqlerrm<>'Offer is unavailable or expired' then raise; end if; end;
end $$;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team2'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team2'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; j jsonb; x jsonb;
begin
  j:=public.tt_engine_snapshot(sid);
  x:=public.tt_business_action(sid,gen_random_uuid(),'decline_offer',jsonb_build_object('offer',current_setting('tt.test.foreign')));
  if (x->>'cash')::bigint<>(j->'companies'->0->>'cash')::bigint or exists(select 1 from public.tt_marketing where session_id=sid) then
    raise exception 'FAIL: decline fee or foreign campaign';
  end if;
end $$;
reset role;
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; c1 uuid:=current_setting('tt.test.c1')::uuid;
begin
  -- Marketing actually changes the engine sales count: 30 standard × 1.25 = 37.
  update public.tt_inventory set quantity=100,cost_basis_paise=6000000 where session_id=sid and company_id=c1 and product_id='earbuds';
  update public.tt_sessions set elapsed_at_anchor_seconds=390,clock_anchor_at=clock_timestamp() where id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if (select units_sold from public.tt_inventory where session_id=sid and company_id=c1 and product_id='earbuds')<>37 then raise exception 'FAIL: marketing sales effect'; end if;
  -- Force the next shared research slot but preserve real interval bounds.
  update tt_private.npc_schedule set due_second=720,kind='research',research_type='manufacturing_optimization',
    product_order=array['laptop','tablet','earbuds','smartwatch','smartphone']
    where session_id=sid and sequence_no=2;
  update public.tt_sessions set elapsed_at_anchor_seconds=720,clock_anchor_at=clock_timestamp() where id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if (select count(*) from public.tt_opportunities where session_id=sid and status='expired')<>13
    or (select count(*) from public.tt_opportunities where session_id=sid and kind='research' and status='offered')<>15 then raise exception 'FAIL: expiration and next offer'; end if;
  update public.tt_sessions set status='paused',clock_anchor_at=null where id=sid;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub',current_setting('tt.test.team'),true),
 set_config('request.jwt.claims',json_build_object('sub',current_setting('tt.test.team'),'role','authenticated')::text,true);
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; b jsonb;
begin
  b:=jsonb_build_object('offer',public.tt_engine_snapshot(sid)->'advisorOffer'->>'id');
  perform set_config('tt.test.researchbody',b::text,true);
  begin
    perform public.tt_business_action(sid,gen_random_uuid(),'accept_offer',b);
    raise exception 'FAIL: paused acceptance';
  exception when raise_exception then if sqlerrm<>'Business actions require a running competition' then raise; end if; end;
end $$;
reset role;
-- The business gate rejects advisor requests before any market event lookup.
update public.tt_sessions set status='market_event',clock_anchor_at=clock_timestamp() where id=current_setting('tt.test.session')::uuid;
set local role authenticated;
do $$
begin
  begin
    perform public.tt_business_action(current_setting('tt.test.session')::uuid,gen_random_uuid(),'accept_offer',current_setting('tt.test.researchbody')::jsonb);
    raise exception 'FAIL: market-window acceptance';
  exception when raise_exception then if sqlerrm<>'Business actions require a running competition' then raise; end if; end;
end $$;
reset role;
update public.tt_sessions set status='running',clock_anchor_at=clock_timestamp() where id=current_setting('tt.test.session')::uuid;
set local role authenticated;
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; b jsonb:=current_setting('tt.test.researchbody')::jsonb;
  j jsonb; x jsonb;
begin
  j:=public.tt_engine_snapshot(sid);
  x:=public.tt_business_action(sid,gen_random_uuid(),'accept_offer',b);
  if (x->>'cash')::bigint<>(j->'companies'->0->>'cash')::bigint-3500000
    or (select count(*) from public.tt_research where session_id=sid and product_id='earbuds' and research_type='manufacturing_optimization')<>1 then
    raise exception 'FAIL: research charge/completion';
  end if;
  perform public.tt_business_action(sid,gen_random_uuid(),'set_line','{"line":1,"product":"earbuds","target":100}');
end $$;
reset role;
do $$
declare sid uuid:=current_setting('tt.test.session')::uuid; c1 uuid:=current_setting('tt.test.c1')::uuid;
begin
  update public.tt_sessions set elapsed_at_anchor_seconds=750,clock_anchor_at=clock_timestamp() where id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if not exists(select 1 from public.tt_production_lines where session_id=sid and company_id=c1 and line_no=1
      and batch_quantity=60 and batch_cost_paise=3240000) then raise exception 'FAIL: research manufacturing effect'; end if;
  update tt_private.npc_schedule set due_second=1080,kind='research',research_type='manufacturing_optimization',
    product_order=array['laptop','tablet','earbuds','smartwatch','smartphone']
    where session_id=sid and sequence_no=3;
  -- Simulated dispatch gate: no new offer if market/catch-up gate is false.
  perform tt_private.npc_tick(sid,1080,false);
  if exists(select 1 from public.tt_opportunities o join tt_private.npc_schedule q on q.id=o.schedule_id
      where q.session_id=sid and q.sequence_no=3) then raise exception 'FAIL: dispatch gate'; end if;
  update public.tt_sessions set elapsed_at_anchor_seconds=1080,clock_anchor_at=clock_timestamp() where id=sid;
  perform tt_private.engine_advance(sid,clock_timestamp(),20);
  if not exists(select 1 from public.tt_opportunities where session_id=sid and company_id=c1 and offered_second=1080 and product_id='smartwatch')
    or not exists(select 1 from public.tt_opportunities where session_id=sid and company_id=current_setting('tt.test.c2')::uuid and offered_second=1080 and product_id='earbuds') then
    raise exception 'FAIL: completed research exclusion and equivalent order';
  end if;
end $$;
rollback;
select 'PASS: shared schedule, scope, eligibility, expiration, accept/retry, decline, marketing sales, research cost, pause/market gates, dispatch gate; rolled back' as result;
