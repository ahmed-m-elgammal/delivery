-- 0039: the customer profile, and the row every order needs.
--
-- Defect this fixes: nothing in the project ever created a public.users row.
-- Sign-in writes auth.users only, so a real customer had no users row at all,
-- and both place_order and add_address refused them: place_order:profile_incomplete
-- and add_address:profile_incomplete. Every real customer failed at the first
-- order, and nothing in the app could repair it (profile_complete is
-- server-managed and no function set it).
--
-- Three pieces:
--   1. a trigger on auth.users that creates the shell users row at sign-in, so
--      the row exists from the first moment and no writer has to create it
--      lazily. Guests (anonymous sign-ins) are skipped on purpose: they browse
--      and cannot order (rules-v1 section 6).
--   2. profile_status(): one honest answer for what is missing, so the app
--      renders only the empty fields instead of provoking one refusal at a time.
--   3. save_profile(name, phone): the one writer for the profile. Safe to call
--      twice and with one field, and the only place that sets profile_complete.
--      The client's own update grant on display_name and phone is revoked, so
--      there is exactly one writer.

-- 1. the shell row at sign-in -------------------------------------------------

create or replace function create_user_shell() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  -- read through to_jsonb so this works whether or not the local auth stub has
  -- the metadata columns (it has only id); on Supabase they are there
  v_meta jsonb := coalesce(to_jsonb(new) -> 'raw_app_meta_data', '{}'::jsonb);
  v_user_meta jsonb := coalesce(to_jsonb(new) -> 'raw_user_meta_data', '{}'::jsonb);
  v_provider text := coalesce(v_meta ->> 'provider', '');
  v_name text;
  v_email text;
begin
  -- guests have no profile and cannot order
  if v_provider not in ('google', 'apple') then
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
create trigger on_auth_user_created after insert on auth.users
  for each row execute function create_user_shell();

-- A customer who signed in before this trigger existed has no users row and
-- would stay stuck on profile_missing until they signed in again. Insert-only
-- and on conflict do nothing, so it can never overwrite a saved name or phone.
insert into users (id, auth_provider, display_name, email)
select u.id,
       to_jsonb(u) -> 'raw_app_meta_data' ->> 'provider',
       left(nullif(btrim(coalesce(
         to_jsonb(u) -> 'raw_user_meta_data' ->> 'full_name',
         to_jsonb(u) -> 'raw_user_meta_data' ->> 'name', '')), ''), 80),
       nullif(btrim(coalesce(to_jsonb(u) ->> 'email', '')), '')
  from auth.users u
 where (to_jsonb(u) -> 'raw_app_meta_data' ->> 'provider') in ('google', 'apple')
   and not exists (select 1 from users x where x.id = u.id)
on conflict (id) do nothing;

-- 2. one answer for what is missing -------------------------------------------

create or replace function profile_status() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_user users%rowtype;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'profile_status:not_signed_in';
  end if;
  select * into v_user from users where id = v_uid and deleted_at is null;

  return jsonb_build_object(
    -- name and phone are the profile; the address is a separate thing the
    -- customer may save first, so it never blocks the profile writer
    'name', coalesce(nullif(btrim(coalesce(v_user.display_name, '')), '') is not null, false),
    'phone', coalesce(nullif(btrim(coalesce(v_user.phone, '')), '') is not null, false),
    'address', exists (
      select 1 from addresses
       where user_id = v_uid and deleted_at is null
    ),
    'complete', coalesce(v_user.profile_complete, false)
  );
end;
$$;

revoke execute on function profile_status() from public;
grant execute on function profile_status() to authenticated;

-- 3. the one writer ------------------------------------------------------------

-- 0018's trigger refuses any client-driven change to profile_complete. The
-- writer is a server function, not a client, so it marks its own transaction
-- and the trigger honours that mark.
create or replace function protect_user_account_fields() returns trigger
language plpgsql as $$
begin
  if auth.uid() is not null and not is_admin()
     and coalesce(current_setting('marketak.profile_writer', true), '') <> 'on' then
    if new.is_flagged is distinct from old.is_flagged
       or new.is_blocked is distinct from old.is_blocked
       or new.refusal_count is distinct from old.refusal_count
       or new.profile_complete is distinct from old.profile_complete
       or new.auth_provider is distinct from old.auth_provider then
      raise exception 'account-control fields are server-managed';
    end if;
  end if;
  return new;
end;
$$;

create or replace function save_profile(
  p_name text default null,
  p_phone text default null
) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_name text := nullif(btrim(coalesce(p_name, '')), '');
  v_phone text := nullif(btrim(coalesce(p_phone, '')), '');
  v_digits text;
  v_user users%rowtype;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'save_profile:not_signed_in';
  end if;
  if not exists (select 1 from users where id = v_uid and deleted_at is null) then
    raise exception using errcode = 'P0001', message = 'save_profile:profile_missing';
  end if;

  -- technical guards, the same shapes add_address uses
  if v_name is not null and length(v_name) > 80 then
    raise exception using errcode = 'P0001', message = 'save_profile:invalid_name';
  end if;
  if v_phone is not null then
    v_digits := regexp_replace(v_phone, '[\s\-+]', '', 'g');
    if length(v_digits) not between 7 and 15 or v_digits !~ '^[0-9]+$' then
      raise exception using errcode = 'P0001', message = 'save_profile:invalid_phone';
    end if;
  end if;

  perform set_config('marketak.profile_writer', 'on', true);

  update users
     set display_name = coalesce(v_name, display_name),
         phone = coalesce(v_phone, phone),
         -- complete means the profile is there: a name and a phone. The
         -- address is judged by place_order, not here.
         profile_complete = (
           coalesce(v_name, display_name) is not null
           and coalesce(v_phone, phone) is not null
         )
   where id = v_uid
  returning * into v_user;

  return profile_status();
end;
$$;

revoke execute on function save_profile(text, text) from public;
grant execute on function save_profile(text, text) to authenticated;

-- one writer: the client keeps locale, and loses the raw name and phone write
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke update (display_name, phone) on users from authenticated;
  end if;
end $$;

-- add_address requires only that the customer has a users row, never a complete
-- profile: on one screen they may save the address before the name. The code it
-- raises for a missing row says exactly that.
do $$
begin
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and p.proname = 'add_address') then
    execute 'comment on function add_address(text, text, double precision, double precision, text, boolean) is '
         || '''The customer''''s own address writer. Requires a users row, never a complete profile: profile_status() is the only judge of completeness.''';
  end if;
end $$;
