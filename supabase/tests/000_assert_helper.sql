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

-- Run what follows as the role the app uses, with the claims the API sets for
-- that user. An assertion made as the schema owner proves the SQL is well
-- formed and the data is there, and says nothing about whether a real caller
-- can read it: the owner holds EXECUTE on every function in the schema and
-- bypasses every policy. 0134 revoked order_code(uuid) from public and anon
-- and granted it to nobody, so every read of the security_invoker audit_feed
-- answered 42501 for every app role while the suite stayed green (0231). One
-- line to opt in:
--
--   select t_as_authenticated('fe310000-0000-4000-8000-000000000001');
--
-- and reset role; when the assertions that need it are done. The runner also
-- resets the role and both claim settings after every file, so a file that
-- forgets cannot leak either into the next one.
create or replace function t_as_authenticated(p_user uuid) returns void
language plpgsql as $f$
begin
  perform set_config('request.jwt.claims',
                     json_build_object('sub', p_user::text,
                                       'role', 'authenticated')::text, false);
  perform set_config('request.jwt.claim.sub', p_user::text, false);
  perform set_config('role', 'authenticated', false);
end $f$;

-- The guest: what the API answers before sign-in. Same shape, no user.
create or replace function t_as_anon() returns void
language plpgsql as $f$
begin
  perform set_config('request.jwt.claims', '{"role":"anon"}', false);
  -- and the single claim the other helper set, or a guest assertion still
  -- answers as the last signed-in user: auth.uid() reads this one first, so a
  -- guest that followed an admin saw every row the admin could. The nil uuid
  -- is a valid uuid that belongs to no user, which is what a guest is.
  perform set_config('request.jwt.claim.sub',
                     '00000000-0000-0000-0000-000000000000', false);
  perform set_config('role', 'anon', false);
end $f$;

do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function t_ms(text) to authenticated';
    -- a test that switches to a role keeps asserting from inside it
    execute 'grant execute on function t_assert(boolean, text), t_as_authenticated(uuid) to authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'grant execute on function t_assert(boolean, text), t_as_authenticated(uuid), t_as_anon() to anon';
  end if;
end $g$;
