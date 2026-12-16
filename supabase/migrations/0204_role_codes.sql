-- 0204: a code that grants the rider role, and the switch that shows the door
-- it is typed into.
--
-- Why this exists. A rider account has to exist before Ali can approve it, and
-- a rider signs in with their own Apple or Google account, so there is no
-- account to hand over and no address or password to create one with (Ali,
-- 16 Dec 2026: Google and Apple only in the app, never email for customers). A
-- code is the smallest thing that turns one signed-in account into a rider
-- without either: it carries a use count and an expiry, so it serves the batch
-- Ali decides when he makes it and then stops. The App Store reviewer takes the
-- same path as a rider, which is what keeps the feature disclosed rather than a
-- review trick.
--
-- What it is not. It is not a sign-in method. It grants the rider role and
-- nothing else: admin is not a value of role_codes.role, and grant_admin (0192)
-- stays the only way to an admin and stays service-role only. Real riders keep
-- the flow that already exists, request_rider_role (0178) and
-- admin_decide_rider (0059); the code is for the case where nobody is free to
-- approve at the moment the account appears.
--
-- Why a new table and not settings. settings_read (0017:152) lets any signed-in
-- user read every key in settings, and 0018 only narrows which keys reach a
-- client through public_settings_keys(). A secret there is a secret printed on
-- the front of the app. role_codes and role_code_redemptions therefore have RLS
-- enabled with no policy at all, so a client's select returns no rows, and every
-- path in or out is one of the functions below. The select grant stays because
-- 007z (0033) requires every public table to carry one: a table with no grant
-- answers 42501 before any policy runs, and an exception list in that guard is
-- how it stops guarding. The trade is deliberate - a direct read of either table
-- now looks like an empty table rather than a refusal, and RLS with no policy is
-- what makes it empty.

-- 1. the code and who used it ------------------------------------------------

create table if not exists role_codes (
  id uuid primary key default gen_random_uuid(),
  -- stored as generated, upper case, no separators: role_code_normalise() is
  -- what a typed code is compared against, so "abcd-efgh" and "ABCDEFGH" are
  -- the same code and the column never holds two spellings of one
  code text not null unique,
  role text not null default 'rider' check (role in ('rider')),
  -- one use unless the admin types a number: how many riders a batch holds is
  -- Ali's call at the moment he makes the code, never a number in here
  max_uses int not null default 1 check (max_uses between 1 and 100),
  used_count int not null default 0 check (used_count >= 0),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  note text,
  created_by uuid references users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint role_codes_used_within_uses check (used_count <= max_uses)
);
create trigger role_codes_updated_at before update on role_codes
  for each row execute function set_updated_at();

-- One row per person who used a code. The primary key is what makes a second
-- redemption by the same account impossible even if two requests arrive at
-- once; used_count on the parent is what makes a second person impossible.
create table if not exists role_code_redemptions (
  code_id uuid not null references role_codes (id) on delete cascade,
  user_id uuid not null references users (id) on delete cascade,
  redeemed_at timestamptz not null default now(),
  primary key (code_id, user_id)
);
create index if not exists role_code_redemptions_user
  on role_code_redemptions (user_id);

-- No policy on purpose. A policy here would be a way to read a live code.
alter table role_codes enable row level security;
alter table role_code_redemptions enable row level security;
revoke all on table role_codes from public, anon, authenticated;
revoke all on table role_code_redemptions from public, anon, authenticated;
-- select only, and RLS with no policy returns no rows: this grant exists so the
-- privilege guard (007z) still holds for every public table, not to open a path.
-- Writes stay refused, and the functions are security definer, so they do not
-- need it either.
grant select on table role_codes to anon, authenticated, service_role;
grant select on table role_code_redemptions to anon, authenticated, service_role;

-- 2. the small pieces ---------------------------------------------------------

-- Every refusal is P0001 with a 'role:<code>' message, the shape 0178 uses for
-- 'rider:<code>', so the app maps one prefix to one set of lines.
create or replace function role_code_fail(p_code text) returns void
language plpgsql as $$
begin
  raise exception 'role:%', p_code using errcode = 'P0001';
end $$;

-- What a typed code is compared as: upper case, letters and digits only. A
-- person reading a code off a screen may add a space or a dash, and neither
-- should cost them an attempt.
create or replace function role_code_normalise(p_code text) returns text
language sql immutable as $$
  select upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'))
$$;

-- Ten characters from an alphabet with no 0/O and no 1/I/L: a code is read off
-- a screen and typed on a phone, so the characters that look like each other
-- are not in it. 30^10 is about 5.9e14, which with single use and an expiry is
-- the whole defence: an RPC has no platform rate limit in front of it.
create or replace function role_code_generate() returns text
language sql volatile as $$
  select string_agg(
           substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789',
                  (floor(random() * 30) + 1)::int, 1), '')
    from generate_series(1, 10)
$$;

-- 3. redeem ------------------------------------------------------------------

-- The caller's own redemption, and the only way a code grants anything.
--
-- The row lock is the point of the function: two people redeeming the same
-- single-use code at the same instant both reach the select, one waits, and the
-- one that waited reads used_count after the first committed, so exactly one
-- gets the role. tools/test_role_code_concurrency.sh is the proof.
create or replace function redeem_role_code(p_code text)
returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_code text := role_code_normalise(p_code);
  v_row role_codes%rowtype;
begin
  -- a guest is an anonymous auth user with no profile row, and guests browse
  -- and cannot order (rules-v1 section 6), so a guest cannot become a rider
  if v_uid is null then
    perform role_code_fail('not_signed_in');
  end if;
  if not exists (select 1 from users u
                  where u.id = v_uid and u.deleted_at is null) then
    perform role_code_fail('not_signed_in');
  end if;
  if v_code = '' then
    perform role_code_fail('code_unusable');
  end if;

  select * into v_row from role_codes where code = v_code for update;

  -- One answer for wrong, expired, used up and revoked. The screen must not be
  -- able to tell a code that never existed from one that did. The evidence is
  -- the function log and the PostgREST log, never an audit row: a row per
  -- failure is a write an attacker can drive. 0206 carries this on the live
  -- function and reorders these checks (see its header).
  if not found then perform role_code_fail('code_unusable'); end if;
  if v_row.revoked_at is not null then perform role_code_fail('code_unusable'); end if;
  if v_row.expires_at <= now() then perform role_code_fail('code_unusable'); end if;
  if v_row.used_count >= v_row.max_uses then perform role_code_fail('code_unusable'); end if;
  if v_row.role <> 'rider' then perform role_code_fail('code_unusable'); end if;

  -- An account that is already a rider is not a failure and costs no use: it
  -- answers the state it holds, the way request_rider_role answers
  -- 'already_a_rider' (0178).
  if exists (select 1 from user_roles ur
              where ur.user_id = v_uid and ur.role = 'rider'
                and ur.status = 'approved') then
    perform role_code_fail('already_a_rider');
  end if;

  -- Driver mode that was taken away is not handed back by a code: 0178 refuses
  -- the same account a new request, and only the team restores it. Without this
  -- an old code would quietly undo a revoke.
  if exists (select 1 from user_roles ur
              where ur.user_id = v_uid and ur.role = 'rider'
                and ur.status = 'revoked') then
    perform role_code_fail('not_eligible');
  end if;

  insert into role_code_redemptions (code_id, user_id) values (v_row.id, v_uid)
  on conflict (code_id, user_id) do nothing;
  if not found then
    perform role_code_fail('already_a_rider');
  end if;

  update role_codes set used_count = used_count + 1 where id = v_row.id;

  -- the one writer of the role (0059). It records the redeemer as the decider;
  -- the decision was Ali's when he made the code, so the row is corrected to
  -- name him, and the audit row below names the code either way.
  perform money_make_rider(v_uid, null);
  update user_roles set decided_by = coalesce(v_row.created_by, v_uid)
   where user_id = v_uid and role = 'rider';

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'role_code_redeemed', 'user_roles', v_uid::text,
          jsonb_build_object('code_id', v_row.id, 'role', v_row.role,
                             'note', v_row.note));

  return 'approved';
end $$;

-- 4. the admin's two calls ---------------------------------------------------

-- Makes the code and answers it. The code is generated here and never accepted
-- from a caller: a browser-chosen code is a browser-chosen secret. One use and
-- a week by default, so a code that names no number is the narrowest one.
create or replace function admin_create_role_code(
  p_uses int default 1,
  p_expires_at timestamptz default null,
  p_note text default null)
returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uses int := coalesce(p_uses, 1);
  v_expires timestamptz := coalesce(p_expires_at, now() + interval '7 days');
  v_code text;
  v_id uuid;
begin
  if auth.uid() is null then
    perform role_code_fail('not_signed_in');
  end if;
  if not is_admin() then
    raise exception 'role:not_admin' using errcode = '42501';
  end if;
  if v_uses < 1 or v_uses > 100 then
    perform role_code_fail('invalid_uses');
  end if;
  if v_expires <= now() then
    perform role_code_fail('invalid_expiry');
  end if;

  for i in 1..5 loop
    v_code := role_code_generate();
    begin
      insert into role_codes (code, role, max_uses, expires_at, note, created_by)
      values (v_code, 'rider', v_uses, v_expires,
              nullif(btrim(coalesce(p_note, '')), ''), auth.uid())
      returning id into v_id;
      exit;
    exception when unique_violation then
      -- one collision in 5.9e14 is a birthday problem nobody will meet, and a
      -- second draw costs nothing
      v_id := null;
    end;
  end loop;
  if v_id is null then
    perform role_code_fail('code_generation_failed');
  end if;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(), 'role_code_created', 'role_codes', v_id::text,
          jsonb_build_object('uses', v_uses, 'expires_at', v_expires,
                             'note', p_note));

  return v_code;
end $$;

-- What the dashboard's riders screen lists: every code with its uses left, its
-- expiry and who redeemed it. One call, because the screen draws one card and a
-- second round trip for the names would only be a chance for the two to
-- disagree. The code itself is in the answer on purpose: the admin has to read
-- it to hand it out, and only an admin can call this.
create or replace function admin_list_role_codes() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then
    perform role_code_fail('not_signed_in');
  end if;
  if not is_admin() then
    raise exception 'role:not_admin' using errcode = '42501';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', c.id,
      'code', c.code,
      'role', c.role,
      'max_uses', c.max_uses,
      'used_count', c.used_count,
      'expires_at', c.expires_at,
      'revoked_at', c.revoked_at,
      'note', c.note,
      'created_at', c.created_at,
      'created_by', u.display_name,
      'redemptions', coalesce((
        select jsonb_agg(jsonb_build_object(
                 'name', ru.display_name,
                 'email', ru.email,
                 'redeemed_at', r.redeemed_at) order by r.redeemed_at desc)
          from role_code_redemptions r
          join users ru on ru.id = r.user_id
         where r.code_id = c.id), '[]'::jsonb)
    ) order by c.created_at desc)
    from role_codes c
    left join users u on u.id = c.created_by), '[]'::jsonb);
end $$;

-- Stops future redemptions. A role already granted is not touched: the code is
-- a door, not a leash. Taking driver mode back is admin_decide_rider with
-- 'revoke' (0059), which also takes the rider offline and ends the shift.
create or replace function admin_revoke_role_code(p_id uuid) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then
    perform role_code_fail('not_signed_in');
  end if;
  if not is_admin() then
    raise exception 'role:not_admin' using errcode = '42501';
  end if;
  if p_id is null then
    perform role_code_fail('code_not_found');
  end if;

  update role_codes set revoked_at = now()
   where id = p_id and revoked_at is null;
  if not found then
    perform role_code_fail('code_not_found');
  end if;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(), 'role_code_revoked', 'role_codes', p_id::text, null);
end $$;

-- 6. who may call what -------------------------------------------------------

revoke all on function role_code_fail(text) from public;
revoke all on function role_code_normalise(text) from public;
revoke all on function role_code_generate() from public;

do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on function role_code_fail(text) from anon';
    execute 'revoke all on function role_code_normalise(text) from anon';
    execute 'revoke all on function role_code_generate() from anon';
    execute 'revoke all on function redeem_role_code(text) from anon';
    execute 'revoke all on function admin_create_role_code(int, timestamptz, text) from anon';
    execute 'revoke all on function admin_revoke_role_code(uuid) from anon';
    execute 'revoke all on function admin_list_role_codes() from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant execute on function redeem_role_code(text) to authenticated';
    execute 'grant execute on function admin_create_role_code(int, timestamptz, text) to authenticated';
    execute 'grant execute on function admin_revoke_role_code(uuid) to authenticated';
    execute 'grant execute on function admin_list_role_codes() to authenticated';
  end if;
end $g$;
