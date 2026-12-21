-- Module 10: shared market decisions, authoritative resolution. Schema 7 -> 8.
begin;
do $$ begin
  if public.tt_schema_version()<>7 then raise exception 'Schema 7 required'; end if;
  if exists(select 1 from public.tt_sessions where status in ('running','paused','market_event')) then raise exception 'Do not migrate during a competition'; end if;
  if tt_private.rehearsal_cron_active() then raise exception 'Deactivate engine Cron first'; end if;
  if exists(select 1 from tt_private.market_templates) or exists(select 1 from public.tt_market_events) then raise exception 'Unexpected existing market data; stop and inspect'; end if;
end $$;
insert into tt_private.market_templates(id,title,description,default_choice) values
('festival_rush','Festival shopping rush','Retailers expect a surge in electronics orders. Choose how to respond.',3),
('quality_alert','Quality assurance alert','Consumer groups are asking for stronger product checks.',3),
('supplier_delay','Supplier delivery disruption','Regional suppliers report delays and higher handling costs.',3),
('trade_expo','Technology trade expo','A local expo offers companies a chance to demonstrate their products.',3),
('service_backlog','Customer support backlog','A rise in support requests is putting pressure on service teams.',3),
('sustainability','Sustainability initiative','A regional programme recognizes firms with efficient work practices.',3),
('retailer_review','Retail partner review','Retail partners are reviewing supplier reliability.',3),
('workplace_audit','Workplace safety audit','An industry-wide audit encourages safer production environments.',3),
('product_showcase','Product innovation showcase','A trade association is highlighting innovative businesses.',3),
('shipping_cost','Delivery cost increase','Carriers are changing handling arrangements across the district.',3),
('inventory_review','Inventory availability review','Buyers are looking for companies that can supply reliably.',3),
('skills_week','Industry skills week','An industry association is offering workforce development opportunities.',3),
('consumer_campaign','Consumer confidence campaign','Customers are comparing service and trust across technology firms.',3),
('factory_award','Manufacturing excellence awards','Industry judges are reviewing the district’s production capability.',3),
('community_day','Community technology day','The city invites companies to support a public technology awareness event.',3);
insert into tt_private.market_template_options(template_id,choice_no,label,description,effect_spec) values
('festival_rush',1,'Launch a festival promotion','Pay ₹18,000 (requires available cash and no unpaid operating bills). Satisfaction +4 points. If requirements fail, option 3 applies instead.','{"fee":1800000,"reward":0,"metric":"none","threshold":0,"satisfaction":4}'::jsonb),
('festival_rush',2,'Offer priority retailer service','Receive ₹12,000 as event income. Requires sales employees ≥ 5 at resolution. Satisfaction +2 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":1200000,"metric":"sales","threshold":5,"satisfaction":2}'::jsonb),
('festival_rush',3,'Keep normal pricing and service','Satisfaction -2 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-2}'::jsonb),
('quality_alert',1,'Fund independent quality checks','Pay ₹22,000 (requires available cash and no unpaid operating bills). Satisfaction +5 points. If requirements fail, option 3 applies instead.','{"fee":2200000,"reward":0,"metric":"none","threshold":0,"satisfaction":5}'::jsonb),
('quality_alert',2,'Assign existing operations team','Requires operations employees ≥ 4 at resolution. Satisfaction +3 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":0,"metric":"operations","threshold":4,"satisfaction":3}'::jsonb),
('quality_alert',3,'Maintain standard inspections','Satisfaction -3 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-3}'::jsonb),
('supplier_delay',1,'Pay for priority logistics','Pay ₹25,000 (requires available cash and no unpaid operating bills). Satisfaction +4 points. If requirements fail, option 3 applies instead.','{"fee":2500000,"reward":0,"metric":"none","threshold":0,"satisfaction":4}'::jsonb),
('supplier_delay',2,'Use internal production coordination','Requires production employees ≥ 7 at resolution. Satisfaction +2 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":0,"metric":"production","threshold":7,"satisfaction":2}'::jsonb),
('supplier_delay',3,'Accept slower service','Satisfaction -3 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-3}'::jsonb),
('trade_expo',1,'Sponsor a demonstration booth','Pay ₹30,000 (requires available cash and no unpaid operating bills). Satisfaction +5 points. If requirements fail, option 3 applies instead.','{"fee":3000000,"reward":0,"metric":"none","threshold":0,"satisfaction":5}'::jsonb),
('trade_expo',2,'Apply for exhibitor allowance','Receive ₹22,000 as event income. Requires company level ≥ 2 at resolution. Satisfaction +1 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":2200000,"metric":"level","threshold":2,"satisfaction":1}'::jsonb),
('trade_expo',3,'Skip the expo','No satisfaction change. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":0}'::jsonb),
('service_backlog',1,'Contract temporary support','Pay ₹17,000 (requires available cash and no unpaid operating bills). Satisfaction +4 points. If requirements fail, option 3 applies instead.','{"fee":1700000,"reward":0,"metric":"none","threshold":0,"satisfaction":4}'::jsonb),
('service_backlog',2,'Use your current operations team','Requires operations employees ≥ 4 at resolution. Satisfaction +3 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":0,"metric":"operations","threshold":4,"satisfaction":3}'::jsonb),
('service_backlog',3,'Handle requests at normal speed','Satisfaction -3 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-3}'::jsonb),
('sustainability',1,'Pay for sustainability certification','Pay ₹24,000 (requires available cash and no unpaid operating bills). Satisfaction +4 points. If requirements fail, option 3 applies instead.','{"fee":2400000,"reward":0,"metric":"none","threshold":0,"satisfaction":4}'::jsonb),
('sustainability',2,'Apply for efficiency award','Receive ₹20,000 as event income. Requires efficiency ≥ 75% at resolution. Satisfaction +2 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":2000000,"metric":"efficiency","threshold":7500,"satisfaction":2}'::jsonb),
('sustainability',3,'Continue existing practices','No satisfaction change. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":0}'::jsonb),
('retailer_review',1,'Fund retail training','Pay ₹16,000 (requires available cash and no unpaid operating bills). Satisfaction +4 points. If requirements fail, option 3 applies instead.','{"fee":1600000,"reward":0,"metric":"none","threshold":0,"satisfaction":4}'::jsonb),
('retailer_review',2,'Qualify for partnership bonus','Receive ₹18,000 as event income. Requires satisfaction ≥ 80% at resolution. Satisfaction +1 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":1800000,"metric":"satisfaction","threshold":80,"satisfaction":1}'::jsonb),
('retailer_review',3,'Keep existing arrangements','Satisfaction -1 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-1}'::jsonb),
('workplace_audit',1,'Hire external safety consultants','Pay ₹20,000 (requires available cash and no unpaid operating bills). Satisfaction +5 points. If requirements fail, option 3 applies instead.','{"fee":2000000,"reward":0,"metric":"none","threshold":0,"satisfaction":5}'::jsonb),
('workplace_audit',2,'Use trained production employees','Requires production employees ≥ 8 at resolution. Satisfaction +3 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":0,"metric":"production","threshold":8,"satisfaction":3}'::jsonb),
('workplace_audit',3,'Retain existing procedures','Satisfaction -3 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-3}'::jsonb),
('product_showcase',1,'Pay for product demonstrations','Pay ₹26,000 (requires available cash and no unpaid operating bills). Satisfaction +5 points. If requirements fail, option 3 applies instead.','{"fee":2600000,"reward":0,"metric":"none","threshold":0,"satisfaction":5}'::jsonb),
('product_showcase',2,'Claim innovation grant','Receive ₹21,000 as event income. Requires completed research projects ≥ 2 at resolution. Satisfaction +2 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":2100000,"metric":"research","threshold":2,"satisfaction":2}'::jsonb),
('product_showcase',3,'Do not participate','No satisfaction change. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":0}'::jsonb),
('shipping_cost',1,'Subsidize customer deliveries','Pay ₹23,000 (requires available cash and no unpaid operating bills). Satisfaction +4 points. If requirements fail, option 3 applies instead.','{"fee":2300000,"reward":0,"metric":"none","threshold":0,"satisfaction":4}'::jsonb),
('shipping_cost',2,'Use upgraded operations equipment','Requires operations workstation level ≥ 2 at resolution. Satisfaction +2 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":0,"metric":"operations_level","threshold":2,"satisfaction":2}'::jsonb),
('shipping_cost',3,'Pass on the disruption','Satisfaction -3 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-3}'::jsonb),
('inventory_review',1,'Pay for inventory coordination','Pay ₹14,000 (requires available cash and no unpaid operating bills). Satisfaction +3 points. If requirements fail, option 3 applies instead.','{"fee":1400000,"reward":0,"metric":"none","threshold":0,"satisfaction":3}'::jsonb),
('inventory_review',2,'Qualify for availability allowance','Receive ₹15,000 as event income. Requires finished stock units ≥ 50 at resolution. Satisfaction +2 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":1500000,"metric":"stock","threshold":50,"satisfaction":2}'::jsonb),
('inventory_review',3,'Keep current arrangements','Satisfaction -1 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-1}'::jsonb),
('skills_week',1,'Sponsor team training','Pay ₹19,000 (requires available cash and no unpaid operating bills). Satisfaction +4 points. If requirements fail, option 3 applies instead.','{"fee":1900000,"reward":0,"metric":"none","threshold":0,"satisfaction":4}'::jsonb),
('skills_week',2,'Qualify for workforce grant','Receive ₹16,000 as event income. Requires total employees ≥ 16 at resolution. Satisfaction +1 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":1600000,"metric":"staff","threshold":16,"satisfaction":1}'::jsonb),
('skills_week',3,'Continue regular work','No satisfaction change. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":0}'::jsonb),
('consumer_campaign',1,'Fund a reassurance campaign','Pay ₹21,000 (requires available cash and no unpaid operating bills). Satisfaction +5 points. If requirements fail, option 3 applies instead.','{"fee":2100000,"reward":0,"metric":"none","threshold":0,"satisfaction":5}'::jsonb),
('consumer_campaign',2,'Qualify for customer trust recognition','Receive ₹20,000 as event income. Requires satisfaction ≥ 85% at resolution. Satisfaction +2 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":2000000,"metric":"satisfaction","threshold":85,"satisfaction":2}'::jsonb),
('consumer_campaign',3,'Make no additional commitment','Satisfaction -2 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-2}'::jsonb),
('factory_award',1,'Commission a process evaluation','Pay ₹28,000 (requires available cash and no unpaid operating bills). Satisfaction +5 points. If requirements fail, option 3 applies instead.','{"fee":2800000,"reward":0,"metric":"none","threshold":0,"satisfaction":5}'::jsonb),
('factory_award',2,'Apply for manufacturing grant','Receive ₹25,000 as event income. Requires production workstation level ≥ 3 at resolution. Satisfaction +2 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":2500000,"metric":"production_level","threshold":3,"satisfaction":2}'::jsonb),
('factory_award',3,'Skip the awards','No satisfaction change. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":0}'::jsonb),
('community_day',1,'Fund a community workshop','Pay ₹20,000 (requires available cash and no unpaid operating bills). Satisfaction +5 points. If requirements fail, option 3 applies instead.','{"fee":2000000,"reward":0,"metric":"none","threshold":0,"satisfaction":5}'::jsonb),
('community_day',2,'Provide a skilled outreach team','Requires sales employees ≥ 6 at resolution. Satisfaction +3 points. If requirements fail, option 3 applies instead.','{"fee":0,"reward":0,"metric":"sales","threshold":6,"satisfaction":3}'::jsonb),
('community_day',3,'Stay focused on normal operations','Satisfaction -1 points. No cash cost. Automatic choice if unanswered.','{"fee":0,"reward":0,"metric":"none","threshold":0,"satisfaction":-1}'::jsonb);

-- Shared deadline, all members see the same announcement; only own decisions are visible.
create function public.tt_market_trigger(p_session_id uuid,p_template_id text)
returns uuid language plpgsql security definer set search_path='' as $$
declare s public.tt_sessions%rowtype; tpl tt_private.market_templates%rowtype;
  eid uuid; elapsed integer; t timestamptz;
begin
  if auth.uid() is null or not tt_private.is_admin(p_session_id) then
    raise exception 'Administrator membership required' using errcode='42501';
  end if;
  select * into strict s from public.tt_sessions where id=p_session_id for update;
  if not s.is_rehearsal then raise exception 'Market controls are rehearsal only until Module 12'; end if;
  select id into eid from public.tt_market_events where session_id=s.id and template_id=p_template_id;
  if found then return eid; end if; -- immutable template per session, safe retry
  if s.status<>'running' then raise exception 'Market launch requires running competition'; end if;
  if exists(select 1 from public.tt_market_events where session_id=s.id and status='open') then
    raise exception 'A market decision is already open';
  end if;
  select * into tpl from tt_private.market_templates where id=p_template_id;
  if not found then raise exception 'Unknown market situation'; end if;
  t:=clock_timestamp(); elapsed:=tt_private.engine_elapsed(s,t);
  if elapsed>5340 then raise exception 'Less than 60 seconds remain'; end if;
  if elapsed/30-s.processed_tick>20 then raise exception 'Engine catching up; wait and retry'; end if;
  perform tt_private.engine_advance(s.id,t,20);
  select * into strict s from public.tt_sessions where id=s.id;
  t:=clock_timestamp(); elapsed:=tt_private.engine_elapsed(s,t);
  if s.status<>'running' or elapsed>5340 then raise exception 'Less than 60 seconds remain'; end if;
  insert into public.tt_market_events(session_id,template_id,title,description,start_second,deadline_second)
    values(s.id,tpl.id,tpl.title,tpl.description,elapsed,elapsed+60) returning id into eid;
  insert into public.tt_market_options(session_id,event_id,choice_no,label,description)
    select s.id,eid,choice_no,label,description from tt_private.market_template_options where template_id=tpl.id;
  -- Restore the decision time lost by optional advisor offers, except at game end.
  update public.tt_opportunities set expires_second=least(5400,expires_second+60)
    where session_id=s.id and status='offered' and expires_second>elapsed;
  update public.tt_sessions set status='market_event',elapsed_at_anchor_seconds=elapsed,clock_anchor_at=t where id=s.id;
  insert into tt_private.admin_audit(session_id,actor_id,request_id,action_name,details)
    values(s.id,auth.uid(),gen_random_uuid(),'market_trigger',jsonb_build_object('event',eid,'template',tpl.id,'deadline',elapsed+60));
  return eid;
end $$;

-- Immutable first confirmed choice; exact retries return the original decision.
create function public.tt_market_submit(p_session_id uuid,p_event_id uuid,p_choice integer)
returns jsonb language plpgsql security definer set search_path='' as $$
declare m public.tt_memberships%rowtype; s public.tt_sessions%rowtype;
  e public.tt_market_events%rowtype; d public.tt_market_decisions%rowtype; sec integer;
begin
  select * into m from public.tt_memberships where session_id=p_session_id and user_id=auth.uid() and role='team';
  if not found then raise exception 'Team membership required' using errcode='42501'; end if;
  if p_event_id is null or p_choice is null or p_choice not between 1 and 3 then raise exception 'Invalid market choice'; end if;
  select * into strict s from public.tt_sessions where id=p_session_id for update;
  select * into e from public.tt_market_events where session_id=s.id and id=p_event_id;
  if not found then raise exception 'Market event unavailable'; end if;
  select * into d from public.tt_market_decisions where session_id=s.id and event_id=e.id and company_id=m.company_id;
  if found then
    if d.timed_out or d.choice_no<>p_choice then raise exception 'Decision already finalized'; end if;
    return jsonb_build_object('choice',d.choice_no,'submitted',d.submitted_second);
  end if;
  sec:=tt_private.engine_elapsed(s,clock_timestamp());
  if s.status<>'market_event' or e.status<>'open' or sec<e.start_second or sec>=e.deadline_second then
    raise exception 'Market decision window is closed or paused';
  end if;
  if not exists(select 1 from public.tt_companies where session_id=s.id and id=m.company_id and name is not null) then
    raise exception 'Company registration required';
  end if;
  insert into public.tt_market_decisions(session_id,company_id,event_id,choice_no,submitted_second)
    values(s.id,m.company_id,e.id,p_choice,sec);
  return jsonb_build_object('choice',p_choice,'submitted',sec);
end $$;

-- Resolve precisely once under the session row lock, using the company state after
-- all economic ticks strictly before the deadline and before the deadline tick.
create function tt_private.market_resolve(p_session uuid,p_event uuid)
returns void language plpgsql set search_path='' as $$
declare e public.tt_market_events%rowtype; tpl tt_private.market_templates%rowtype;
  c public.tt_companies%rowtype; d public.tt_market_decisions%rowtype;
  spec jsonb; metric text; measured bigint; fee bigint; reward bigint;
  sat integer; new_sat integer; applied integer; fallback boolean;
begin
  select * into strict e from public.tt_market_events where session_id=p_session and id=p_event for update;
  if e.status='resolved' then return; end if;
  select * into strict tpl from tt_private.market_templates where id=e.template_id;
  insert into public.tt_market_decisions(session_id,company_id,event_id,choice_no,submitted_second,timed_out)
    select p_session,id,e.id,tpl.default_choice,e.deadline_second,true
    from public.tt_companies where session_id=p_session
    on conflict(session_id,company_id,event_id) do nothing;
  for c in select * from public.tt_companies where session_id=p_session order by slot for update loop
    select * into strict d from public.tt_market_decisions where session_id=p_session and event_id=e.id and company_id=c.id;
    applied:=d.choice_no;
    select effect_spec into strict spec from tt_private.market_template_options where template_id=tpl.id and choice_no=applied;
    metric:=spec->>'metric'; measured:=0;
    case metric
      when 'none' then measured:=0;
      when 'level' then measured:=c.level;
      when 'satisfaction' then measured:=c.satisfaction;
      when 'efficiency' then measured:=c.efficiency_bp;
      when 'sales' then select employee_count into strict measured from public.tt_workforce where session_id=p_session and company_id=c.id and department='sales';
      when 'operations' then select employee_count into strict measured from public.tt_workforce where session_id=p_session and company_id=c.id and department='operations';
      when 'production' then select employee_count into strict measured from public.tt_workforce where session_id=p_session and company_id=c.id and department='production';
      when 'staff' then select coalesce(sum(employee_count),0) into measured from public.tt_workforce where session_id=p_session and company_id=c.id;
      when 'research' then select count(*) into measured from public.tt_research where session_id=p_session and company_id=c.id;
      when 'stock' then select coalesce(sum(quantity),0) into measured from public.tt_inventory where session_id=p_session and company_id=c.id;
      when 'operations_level' then select level into strict measured from public.tt_workstations where session_id=p_session and company_id=c.id and department='operations';
      when 'production_level' then select level into strict measured from public.tt_workstations where session_id=p_session and company_id=c.id and department='production';
      else raise exception 'Unknown market metric';
    end case;
    fee:=(spec->>'fee')::bigint;
    fallback:=measured<(spec->>'threshold')::bigint or (fee>0 and (c.cash_paise<fee or c.operating_arrears_paise>0));
    if fallback then
      applied:=tpl.default_choice;
      select effect_spec into strict spec from tt_private.market_template_options where template_id=tpl.id and choice_no=applied;
    end if;
    fee:=(spec->>'fee')::bigint; reward:=(spec->>'reward')::bigint; sat:=(spec->>'satisfaction')::integer;
    new_sat:=greatest(0,least(100,c.satisfaction+sat));
    if fee<>0 or reward<>0 then
      perform tt_private.engine_post(p_session,c.id,e.deadline_second,'market:'||e.id::text,'market_outcome',reward-fee,reward,fee,e.title);
    end if;
    update public.tt_companies set satisfaction=new_sat,state_version=state_version+1,updated_at=clock_timestamp() where id=c.id;
    update public.tt_market_decisions set resolved_second=e.deadline_second,
      outcome=jsonb_build_object('appliedChoice',applied,'fallback',fallback,'cashDelta',reward-fee,
        'profitDelta',reward-fee,'satisfactionDelta',new_sat-c.satisfaction)
      where session_id=p_session and event_id=e.id and company_id=c.id;
  end loop;
  update public.tt_market_events set status='resolved' where session_id=p_session and id=e.id;
  update public.tt_sessions set status='running' where id=p_session and status='market_event';
end $$;

create or replace function tt_private.engine_advance(p_session uuid,p_now timestamptz,p_max_ticks integer default 20)
returns integer language plpgsql set search_path='' as $$
declare s public.tt_sessions%rowtype; target integer; n integer; c uuid; e public.tt_market_events%rowtype; elapsed integer;
begin
  if p_max_ticks not between 1 and 180 then raise exception 'Invalid catch-up bound'; end if;
  select * into strict s from public.tt_sessions where id=p_session for update;
  if s.status not in ('running','market_event') then return s.processed_tick; end if;
  elapsed:=tt_private.engine_elapsed(s,p_now);
  target:=least(elapsed/30,s.processed_tick+p_max_ticks);
  if s.status='market_event' then
    select * into strict e from public.tt_market_events where session_id=s.id and status='open';
  end if;
  for n in s.processed_tick+1..target loop
    if s.status='market_event' and n*30>=e.deadline_second then
      perform tt_private.market_resolve(s.id,e.id); s.status:='running';
    end if;
    insert into tt_private.tick_runs(session_id,tick_no) values(s.id,n);
    for c in select id from public.tt_companies where session_id=s.id order by slot loop
      perform tt_private.engine_company_tick(s.id,c,n);
    end loop;
    perform tt_private.npc_tick(s.id,n*30,s.status='running' and n=target and n=elapsed/30);
    update public.tt_sessions set processed_tick=n where id=s.id;
  end loop;
  -- Deadline can fall between ticks. Resolve only after every earlier tick is processed.
  if s.status='market_event' and elapsed>=e.deadline_second and target>=(e.deadline_second-1)/30 then
    perform tt_private.market_resolve(s.id,e.id); s.status:='running';
  end if;
  if target=180 and s.status='running' then
    update public.tt_sessions set status='finished',elapsed_at_anchor_seconds=5400,clock_anchor_at=null,finished_at=p_now where id=s.id;
  end if;
  return greatest(s.processed_tick,target);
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
    if s.status not in ('running','market_event') then raise exception 'Only an active competition can be paused'; end if;
    elapsed:=tt_private.engine_elapsed(s,t);
    if elapsed/30-s.processed_tick>20 then raise exception 'Engine catching up; wait and retry'; end if;
    done:=tt_private.engine_advance(s.id,t,20);
    if done<180 then
      update public.tt_sessions set status='paused',elapsed_at_anchor_seconds=elapsed,clock_anchor_at=null where id=s.id;
    end if;
  else
    if s.status<>'paused' then raise exception 'Only a paused competition can resume'; end if;
    update public.tt_sessions set status=case when exists(select 1 from public.tt_market_events where session_id=s.id and status='open') then 'market_event' else 'running' end,clock_anchor_at=t where id=s.id;
  end if;
  select * into strict s from public.tt_sessions where id=p_session_id;
  insert into tt_private.admin_audit(session_id,actor_id,request_id,action_name,details)
    values(s.id,auth.uid(),p_request_id,'engine_'||p_command,jsonb_build_object('status',s.status));
  return s.status;
end $$;



create or replace function public.tt_engine_snapshot(p_session_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare s public.tt_sessions%rowtype; m public.tt_memberships%rowtype; result jsonb; market jsonb;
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
  select jsonb_build_object('id',e.id,'title',e.title,'description',e.description,
    'start',e.start_second,'deadline',e.deadline_second,
    'options',(select jsonb_agg(jsonb_build_object('choice',o.choice_no,'label',o.label,'description',o.description) order by o.choice_no)
      from public.tt_market_options o where o.session_id=s.id and o.event_id=e.id),
    'submittedChoice',(select d.choice_no from public.tt_market_decisions d where d.session_id=s.id and d.event_id=e.id and d.company_id=m.company_id))
    into market from public.tt_market_events e where e.session_id=s.id and e.status='open';
  result:=result||jsonb_build_object('marketEvent',market);
  if m.role='admin' then
    result:=result||jsonb_build_object(
      'marketTemplates',(select jsonb_agg(jsonb_build_object('id',t.id,'title',t.title,'description',t.description,
        'used',exists(select 1 from public.tt_market_events e where e.session_id=s.id and e.template_id=t.id),
        'options',(select jsonb_agg(jsonb_build_object('choice',o.choice_no,'label',o.label,'description',o.description) order by o.choice_no)
          from tt_private.market_template_options o where o.template_id=t.id)) order by t.id) from tt_private.market_templates t),
      'marketSubmitted',(select count(*) from public.tt_market_decisions d where d.session_id=s.id and d.event_id=(market->>'id')::uuid));
  else
    result:=result||jsonb_build_object('marketResult',(select jsonb_build_object('id',e.id,'title',e.title,'choice',d.choice_no,
      'timedOut',d.timed_out,'label',o.label,'resolved',d.resolved_second,'outcome',d.outcome)
      from public.tt_market_decisions d join public.tt_market_events e on e.session_id=d.session_id and e.id=d.event_id
      join public.tt_market_options o on o.session_id=d.session_id and o.event_id=d.event_id and o.choice_no=(d.outcome->>'appliedChoice')::integer
      where d.session_id=s.id and d.company_id=m.company_id and d.resolved_second is not null
      order by d.resolved_second desc,e.id desc limit 1));
  end if;
  return result;
end $$;
revoke all on function tt_private.market_resolve(uuid,uuid) from public,anon,authenticated;
revoke all on function public.tt_market_trigger(uuid,text),public.tt_market_submit(uuid,uuid,integer) from public,anon,authenticated;
grant execute on function public.tt_market_trigger(uuid,text),public.tt_market_submit(uuid,uuid,integer) to authenticated;
update tt_private.schema_version set version=8 where singleton;
commit;
