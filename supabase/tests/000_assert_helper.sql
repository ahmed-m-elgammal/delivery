-- tiny assertion helper used by every test file
create or replace function t_assert(p_ok boolean, p_msg text) returns void
language plpgsql as $$
begin
  if not coalesce(p_ok, false) then
    raise exception 'TEST FAILED: %', p_msg;
  end if;
end;
$$;

-- Runs one statement and answers 'ok', or the P0001 message a guard raised, so a
-- test can assert the refusal it expects. One definition for the whole suite:
-- every test file shares the session this is created in.
create or replace function t_ms(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function t_ms(text) to authenticated';
  end if;
end $g$;
