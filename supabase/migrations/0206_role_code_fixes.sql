-- 0206: what the review found on 0204, fixed here because a landed migration is
-- not edited.
--
-- 1. A code no longer makes a rider out of an account nobody can ring. 0178
--    refuses a request with no phone ('rider:no_phone') because Ali decides
--    from a number he can call, and a rider with no number lands on the board
--    and in the riders list. The code path now asks the same question and
--    answers with the same refusal, so the screen words it the same way.
-- 2. The audit row money_make_rider writes named the caller: the customer
--    typing the code, under a label that says an admin did it. It now takes an
--    actor and a label, and the code path passes the admin who made the code
--    and the code's id. Its body is 0185's, kept clause for clause: the account
--    check, the locks, the use_restore refusal and the generation rotation all
--    stay, because Add Rider's rules are not this migration's to change.
-- 3. Every revoke here starts from PUBLIC. Postgres grants EXECUTE to PUBLIC
--    when a function is created, and revoking from anon does not take that
--    away. Nothing was reachable today because each function refuses a null
--    uid first, but it is an invariant worth holding, and 204 now asserts it.
-- 4. The code is drawn from gen_random_uuid() rather than random(): the
--    entropy was already fine, and this removes a predictable stream shared by
--    a pooled backend.
-- 5. The admin list is bounded, and carries the index it orders by.
-- 6. A row Ali rejected is refused by name, and the refusal says what to do
--    about it. 0185's money_make_rider refuses a rejected or revoked row with
--    use_restore, and a code that got that far would spend a use and then abort
--    with an error the app cannot word. A code is not a second yes: it may
--    carry several uses, so a batch code would quietly re-approve someone he
--    turned down, and a role granted is much harder to undo than a grant
--    withheld. His refusal stands until he acts again, and the person reads
--    that they were turned down and need a new invitation. This is deliberate,
--    not a gap left by restoring 0185's body: revoked stays not_eligible,
--    rejected gets request_rejected, and neither spends a use.
-- 7. This file replaces redeem_role_code whole, so it carries the check reorder
--    CI found on 0204 (f674121) rather than undoing it: the code's own state
--    (revoked, expired) is refused first, then an account that is already a
--    rider is told so, and only then exhaustion. A rider redeeming their own
--    single-use code again must hear "you are already a rider", not "this code
--    is unusable", because running out of uses is a state their own redemption
--    created while expiry and revocation are states of the code.

-- 1. the generator ------------------------------------------------------------

create or replace function role_code_generate() returns text
language sql volatile as $$
  select string_agg(
           substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789',
                  (get_byte(uuid_send(gen_random_uuid()), g) % 30) + 1, 1), '')
    from generate_series(0, 9) as g
$$;

-- 2. money_make_rider names the actor, and what carried the decision ----------

drop function if exists money_make_rider(uuid, uuid);

-- 0185's body, unchanged except for the actor and the label: the account check,
-- the locks, the use_restore refusal and the generation rotation are all there
-- because something depends on them, and a review fix is not the place to drop
-- one. The only difference is who the row names as the decider.
create or replace function money_make_rider(
  p_user uuid,
  p_vendor uuid,
  p_actor uuid default null,
  p_via text default 'admin')
returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_before text;
  v_deleted timestamptz;
  v_generation uuid;
  v_new uuid;
  v_actor uuid := coalesce(p_actor, auth.uid());
begin
  select u.deleted_at into v_deleted from users u where u.id = p_user for no key update;
  if not found or v_deleted is not null then
    perform money_fail('no_account');
  end if;
  select ur.status, ur.request_generation into v_before, v_generation
    from user_roles ur
   where ur.user_id = p_user and ur.role = 'rider'
     for update;
  if v_before in ('rejected', 'revoked') then
    perform money_fail('use_restore');
  end if;
  insert into user_roles (user_id, role, status, decided_by, decided_at,
                          request_generation, decision_revision)
  values (p_user, 'rider', 'approved', v_actor, now(),
          gen_random_uuid(), gen_random_uuid())
  on conflict (user_id, role) do update
    set status = 'approved', decided_by = v_actor, decided_at = now(),
        decision_revision = gen_random_uuid()
  returning request_generation, decision_revision into v_generation, v_new;
  insert into riders (user_id) values (p_user) on conflict do nothing;
  if p_vendor is not null then
    perform admin_link_rider(p_user, p_vendor);
  end if;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_actor, 'rider_added_by_admin', 'user_roles', p_user::text,
          jsonb_build_object('status_from', coalesce(v_before, 'none'),
                             'status_to', 'approved',
                             'via', coalesce(p_via, 'admin'),
                             'request_generation', v_generation,
                             'decision_revision', v_new));
end $$;

-- 3. redeem, with the phone check and the code's creator as the actor ---------

create or replace function redeem_role_code(p_code text)
returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_code text := role_code_normalise(p_code);
  v_row role_codes%rowtype;
begin
  if v_uid is null then
    perform role_code_fail('not_signed_in');
  end if;
  if not exists (select 1 from users u
                  where u.id = v_uid and u.deleted_at is null) then
    perform role_code_fail('not_signed_in');
  end if;

  -- 0182's question, not one of our own: a number that is not 7 to 15 digits
  -- after stripping is not one Ali can ring, so the two paths agree about who
  -- can be a rider
  if rider_request_phone(v_uid) is null then
    raise exception 'rider:no_phone' using errcode = 'P0001';
  end if;

  if v_code = '' then
    perform role_code_fail('code_unusable');
  end if;

  select * into v_row from role_codes where code = v_code for update;

  -- One answer for wrong, expired, used up and revoked: the screen must not be
  -- able to tell a code that never existed from one that did. The difference
  -- is recorded by the function log and the PostgREST log, not by an audit row:
  -- a row per failure would be a write an attacker can drive.
  -- the code's own state first: revoked and expired are states of the code
  if not found then perform role_code_fail('code_unusable'); end if;
  if v_row.revoked_at is not null then perform role_code_fail('code_unusable'); end if;
  if v_row.expires_at <= now() then perform role_code_fail('code_unusable'); end if;
  if v_row.role <> 'rider' then perform role_code_fail('code_unusable'); end if;

  -- then who is asking. Already a rider beats "used up": running out of uses is
  -- a state their own redemption created (0204 at f674121)
  if exists (select 1 from user_roles ur
              where ur.user_id = v_uid and ur.role = 'rider'
                and ur.status = 'approved') then
    perform role_code_fail('already_a_rider');
  end if;
  if exists (select 1 from user_roles ur
              where ur.user_id = v_uid and ur.role = 'rider'
                and ur.status = 'revoked') then
    perform role_code_fail('not_eligible');
  end if;
  -- a refusal is the admin's, and a code does not overturn it: a multi-use code
  -- handed to a batch would otherwise re-approve someone he turned down
  if exists (select 1 from user_roles ur
              where ur.user_id = v_uid and ur.role = 'rider'
                and ur.status = 'rejected') then
    perform role_code_fail('request_rejected');
  end if;

  if v_row.used_count >= v_row.max_uses then perform role_code_fail('code_unusable'); end if;

  insert into role_code_redemptions (code_id, user_id) values (v_row.id, v_uid)
  on conflict (code_id, user_id) do nothing;
  if not found then
    perform role_code_fail('already_a_rider');
  end if;

  update role_codes set used_count = used_count + 1 where id = v_row.id;

  -- the decision was the admin's when he made the code, so he is the actor and
  -- the code is what carried it
  perform money_make_rider(v_uid, null, v_row.created_by, 'role_code:' || v_row.id::text);

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'role_code_redeemed', 'user_roles', v_uid::text,
          jsonb_build_object('code_id', v_row.id, 'role', v_row.role,
                             'note', v_row.note));

  return 'approved';
end $$;

-- 4. the admin list, bounded and indexed -------------------------------------

create index if not exists role_codes_created_at on role_codes (created_at desc);

-- the unbounded signature has to go: it carries PUBLIC execute and both the
-- dashboard and 204 call it with no arguments, so leaving it would mean the
-- bounded read never runs
drop function if exists admin_list_role_codes();

create or replace function admin_list_role_codes(p_limit int default 50)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_limit int := least(greatest(coalesce(p_limit, 50), 1), 200);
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
    from (select * from role_codes order by created_at desc limit v_limit) c
    left join users u on u.id = c.created_by), '[]'::jsonb);
end $$;

-- 5. privileges, from PUBLIC first ------------------------------------------

revoke all on function role_code_generate() from public;
revoke all on function money_make_rider(uuid, uuid, uuid, text) from public;
revoke all on function redeem_role_code(text) from public;
revoke all on function admin_create_role_code(int, timestamptz, text) from public;
revoke all on function admin_revoke_role_code(uuid) from public;
revoke all on function admin_list_role_codes(int) from public;

do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on function money_make_rider(uuid, uuid, uuid, text) from anon';
    execute 'revoke all on function role_code_generate() from anon';
    execute 'revoke all on function redeem_role_code(text) from anon';
    execute 'revoke all on function admin_create_role_code(int, timestamptz, text) from anon';
    execute 'revoke all on function admin_revoke_role_code(uuid) from anon';
    execute 'revoke all on function admin_list_role_codes(int) from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke all on function money_make_rider(uuid, uuid, uuid, text) from authenticated';
    execute 'grant execute on function redeem_role_code(text) to authenticated';
    execute 'grant execute on function admin_create_role_code(int, timestamptz, text) to authenticated';
    execute 'grant execute on function admin_revoke_role_code(uuid) to authenticated';
    execute 'grant execute on function admin_list_role_codes(int) to authenticated';
  end if;
end $g$;
