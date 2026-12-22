-- OPTIONAL DEVELOPMENT ONLY. Do not use for the real event.
-- Run only when explicitly ready to do a real browser rehearsal. Cron must be OFF.
-- Existing test names are retained, remaining names temporarily filled.
begin;
do $$
declare s public.tt_sessions%rowtype;
begin
  if public.tt_schema_version()<>10 then raise exception 'Schema 10 required'; end if;
  if tt_private.rehearsal_cron_active() then raise exception 'Deactivate engine Cron first'; end if;
  select * into strict s from public.tt_sessions where status='waiting' for update;
  if s.processed_tick<>0 or s.elapsed_at_anchor_seconds<>0
    or exists(select 1 from public.tt_results where session_id=s.id)
    or exists(select 1 from tt_private.action_receipts where session_id=s.id)
    or (select count(*) from public.tt_companies where session_id=s.id and cash_paise=100000000 and level=1)<>(select count(*) from public.tt_companies where session_id=s.id)
    then raise exception 'Fresh waiting competition required'; end if;
  update public.tt_companies set name='M12 Rehearsal Team '||lpad(slot::text,2,'0'),updated_at=clock_timestamp(),state_version=state_version+1
    where session_id=s.id and name is null;
  update public.tt_sessions set name='Tech Tycoon - M12 Rehearsal',is_rehearsal=true where id=s.id;
end $$;
commit;
select s.id,s.name,s.status,s.is_rehearsal,count(c.name) as registered
from public.tt_sessions s join public.tt_companies c on c.session_id=s.id
where s.status='waiting' group by s.id;
