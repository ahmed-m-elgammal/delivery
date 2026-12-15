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
-- updates auth.users.last_sign_in_at on every sign-in, so an AFTER INSERT OR
-- UPDATE trigger reaches an existing auth user the next time they sign in.
-- The function keeps its shape: insert when missing, never overwrite.
--
-- Deliberately unchanged: the provider gate. An email-and-password login still
-- gets no row, because users.auth_provider only accepts google and apple
-- (0002_users.sql:15) and which side of that fork to take is item J in
-- docs/production-go-live.md part 12, a decision Ali has not made. This
-- migration repairs accounts that sign in with Google or Apple; it does not
-- decide J. supabase/tests/191_profile_row_on_every_sign_in.sql pins that, so
-- the day the gate changes a test says so.

create or replace function create_user_shell() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_meta jsonb := coalesce(to_jsonb(new) -> 'raw_app_meta_data', '{}'::jsonb);
  v_user_meta jsonb := coalesce(to_jsonb(new) -> 'raw_user_meta_data', '{}'::jsonb);
  v_provider text := coalesce(v_meta ->> 'provider', '');
  v_name text;
  v_email text;
begin
  -- a linked identity names its providers in a list, and the app only signs in
  -- with Google or Apple: either one is a real customer
  if v_provider not in ('google', 'apple') then
    select t.p into v_provider
      from jsonb_array_elements_text(
             coalesce(v_meta -> 'providers', '[]'::jsonb)) as t(p)
     where t.p in ('google', 'apple')
     limit 1;
  end if;

  -- guests have no profile and cannot order (rules-v1 section 6)
  if v_provider is null or v_provider not in ('google', 'apple') then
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

-- The one-time backfill repairs the accounts already in this state, so nobody
-- waits for their next sign-in. Same rule as 0039: insert only, never
-- overwrite a saved name or phone, and skip guests.
with pending as (
  select u.id,
         coalesce(
           case when to_jsonb(u) -> 'raw_app_meta_data' ->> 'provider'
                     in ('google', 'apple')
                then to_jsonb(u) -> 'raw_app_meta_data' ->> 'provider' end,
           (select t.p
              from jsonb_array_elements_text(
                     coalesce(to_jsonb(u) -> 'raw_app_meta_data' -> 'providers',
                              '[]'::jsonb)) as t(p)
             where t.p in ('google', 'apple')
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
