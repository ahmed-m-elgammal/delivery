-- 0191: a sign-in repairs the profile row it should have had.
--
-- What was wrong. 0039 creates the shell users row from a trigger on
-- auth.users, but only AFTER INSERT and only for provider google/apple
-- (0039_profile.sql:24-53). It therefore covers a brand-new auth user and
-- nothing else:
--   * an auth user that existed before 0039 (its backfill, 0039:57-70, ran
--     once, at migration time);
--   * an auth user created by anything that is not a fresh insert, e.g. a
--     legacy email/other-provider user whose identity is linked to the
--     existing auth row on their first Google sign-in: no INSERT happens, so
--     no row is ever created.
-- Such an account has no public.users row forever, and every write that needs
-- the profile fails: register_device_token's insert violates
-- device_tokens_user_id_fkey (0002_users.sql:51) and PostgREST answers 409,
-- and save_profile answers 'save_profile:profile_missing' (0039).
--
-- The fix is the same trigger on the sign-in that already happens: GoTrue
-- writes auth.users on every sign-in, so an AFTER INSERT OR UPDATE trigger
-- reaches an existing auth user the next time they sign in. The function keeps
-- its shape: insert when missing, never overwrite.
--
-- Email and password is a supported provider from today. Ali, 15 Dec 2026
-- (Signal 1797337211142): staff sign in to the dashboards with an email
-- address, so 0002's provider check accepts 'email' and the trigger creates the
-- row for an email sign-in the way it already did for Google and Apple. Until
-- this migration an email login could never have a profile row at all, which
-- is what blocked the first admin and the first vendor owner
-- (docs/production-go-live.md part 6, item J).
--
-- What this migration does not do: it says nothing about who may be an admin.
-- Admin identity is a row in user_roles; no email address decides it, and no
-- address rule is added here or anywhere else. Guests are still excluded: an
-- anonymous sign-in gets no row, because a guest browses and cannot order
-- (rules-v1 section 6).

-- 1. email becomes a legal provider ------------------------------------------
-- 0002 wrote the check inline, so its name is whatever Postgres chose. Drop
-- every check that names auth_provider, then add the relaxed one under a name
-- of our own. Re-running this drops and re-adds the same constraint.
do $$
declare c record;
begin
  for c in
    select conname
      from pg_constraint
     where conrelid = 'users'::regclass
       and contype = 'c'
       and pg_get_constraintdef(oid) ilike '%auth_provider%'
  loop
    execute format('alter table users drop constraint %I', c.conname);
  end loop;
end $$;

alter table users add constraint users_auth_provider_check
  check (auth_provider in ('google', 'apple', 'email'));

-- 2. the shell row at every sign-in ------------------------------------------
create or replace function create_user_shell() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_meta jsonb := coalesce(to_jsonb(new) -> 'raw_app_meta_data', '{}'::jsonb);
  v_user_meta jsonb := coalesce(to_jsonb(new) -> 'raw_user_meta_data', '{}'::jsonb);
  v_provider text := coalesce(v_meta ->> 'provider', '');
  v_name text;
  v_email text;
begin
  -- A linked identity names its providers in a list rather than a name. Google
  -- or Apple wins over email there, because that is the account the customer
  -- actually signed in with, and it is what this trigger recorded before email
  -- was a legal provider.
  if v_provider not in ('google', 'apple', 'email') then
    select t.p into v_provider
      from jsonb_array_elements_text(
             coalesce(v_meta -> 'providers', '[]'::jsonb)) as t(p)
     where t.p in ('google', 'apple')
     limit 1;
    if v_provider is null then
      select t.p into v_provider
        from jsonb_array_elements_text(
               coalesce(v_meta -> 'providers', '[]'::jsonb)) as t(p)
       where t.p = 'email'
       limit 1;
    end if;
  end if;

  -- guests have no profile and cannot order (rules-v1 section 6)
  if v_provider is null or v_provider not in ('google', 'apple', 'email') then
    return new;
  end if;

  v_name := nullif(btrim(coalesce(
    v_user_meta ->> 'full_name', v_user_meta ->> 'name', '')), '');
  v_email := nullif(btrim(coalesce(to_jsonb(new) ->> 'email', '')), '');

  insert into users (id, auth_provider, display_name, email)
  values (new.id, v_provider, left(v_name, 80), v_email)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert or update on auth.users
  for each row execute function create_user_shell();

-- 3. the accounts already in this state --------------------------------------
-- Nobody waits for their next sign-in. Same rule as 0039: insert only, never
-- overwrite a saved name or phone, and skip guests. On a fresh project this
-- inserts nothing.
with pending as (
  select u.id,
         coalesce(
           case when to_jsonb(u) -> 'raw_app_meta_data' ->> 'provider'
                     in ('google', 'apple', 'email')
                then to_jsonb(u) -> 'raw_app_meta_data' ->> 'provider' end,
           (select t.p
              from jsonb_array_elements_text(
                     coalesce(to_jsonb(u) -> 'raw_app_meta_data' -> 'providers',
                              '[]'::jsonb)) as t(p)
             where t.p in ('google', 'apple')
             limit 1),
           (select t.p
              from jsonb_array_elements_text(
                     coalesce(to_jsonb(u) -> 'raw_app_meta_data' -> 'providers',
                              '[]'::jsonb)) as t(p)
             where t.p = 'email'
             limit 1)
         ) as provider,
         left(nullif(btrim(coalesce(
           to_jsonb(u) -> 'raw_user_meta_data' ->> 'full_name',
           to_jsonb(u) -> 'raw_user_meta_data' ->> 'name', '')), ''), 80) as name,
         nullif(btrim(coalesce(to_jsonb(u) ->> 'email', '')), '') as email
    from auth.users u
   where not exists (select 1 from users x where x.id = u.id)
)
insert into users (id, auth_provider, display_name, email)
select id, provider, name, email
  from pending
 where provider is not null
on conflict (id) do nothing;
