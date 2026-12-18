-- Safe read-only checks using the real Postgres browser roles, without an Auth account.
-- Execute the entire file together, as postgres. Transaction ends with rollback.
-- A genuine two-team/admin JWT isolation test is required after Module 4 provisioning.
begin;
set local role authenticated;
set local request.jwt.claims = '{}';
set local request.jwt.claim.sub = '';
do $$
begin
  if exists (select 1 from public.tt_products) or
     exists (select 1 from public.tt_companies) or
     exists (select 1 from public.tt_memberships) or
     exists (select 1 from public.tt_results) then
    raise exception 'FAIL: unmapped browser role can see protected rows';
  end if;
  if public.tt_schema_version() is distinct from 3 then
    raise exception 'FAIL: authenticated health check';
  end if;
end $$;
reset role;
set local role anon;
do $$
begin
  if public.tt_schema_version() is distinct from 3 then
    raise exception 'FAIL: anonymous health check';
  end if;
  begin
    perform 1 from public.tt_products;
    raise exception 'FAIL: anonymous catalogue read unexpectedly permitted';
  exception when insufficient_privilege then
    null;
  end;
  begin
    update public.tt_companies set cash_paise=999999999;
    raise exception 'FAIL: anonymous company update unexpectedly permitted';
  exception when insufficient_privilege then
    null;
  end;
end $$;
reset role;
set local role authenticated;
do $$
begin
  begin
    update public.tt_companies set cash_paise=999999999;
    raise exception 'FAIL: authenticated company update unexpectedly permitted';
  exception when insufficient_privilege then
    null;
  end;
end $$;
reset role;
rollback;
select 'PASS: unmapped and anonymous access checks; direct company writes denied' as result;
