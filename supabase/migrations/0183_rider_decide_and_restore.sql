-- 0183: the admin's side of a driver-mode decision, as the second review of #640
-- settled it: an explicit restore, every decision bound to the application the
-- admin had on screen, a manual Add Rider that is recorded, and a queue payload
-- that carries the token.
--
-- 0182 owns the request, the generation and the phone; this file owns the
-- decision. They are separate files because of the file-size rule (AGENTS.md
-- rule 4), and both are new numbers rather than edits of 0181 because 0181 has
-- already run on the CI database and on marketak-test.
--
-- admin_decide_rider(p_user, p_decision, p_expected_generation)
--   * four decisions, each its own word: 'approve' and 'reject' decide a pending
--     request, 'revoke' takes driver mode from an approved rider, and 'restore'
--     puts it back for a rejected or a revoked one. Approve no longer doubles as
--     restore: the review's HIGH finding was that an old dashboard's two-argument
--     Approve resolved through a default and quietly became a restore.
--   * the default is gone, so a two-argument call does not resolve at all. A
--     null generation fails closed here with 'admin_money:request_changed', and
--     the dashboard reads the queue again.
--   * the row is locked and read once: its status and its request_generation
--     must both be the ones the admin saw. A generation that does not match is
--     'admin_money:request_changed' and nothing changes. Because the token is a
--     uuid minted per request (0181), two submissions in one transaction cannot
--     share it the way now() could.
--   * approve and restore both require a live applicant: a soft-deleted account
--     (0174) cannot be put back on the board ('admin_money:no_account').
--   * revoke needs an approved row, so a pending request is decided, never
--     revoked; approve/reject need a pending row, so a decided one is restored,
--     never approved; restore needs a rejected or a revoked row.
--   * the audit_log row names the status it moved from and to, for all four.
--
-- money_make_rider(p_user, p_vendor) (0059:80-89, Add Rider and the old approve)
--   * it upserted 'approved' over any previous status and wrote nothing down, so
--     a manual Add Rider could lift a refusal or a revoke invisibly. It now
--     writes one audit_log row, action 'rider_added_by_admin', carrying the
--     status it found and whether that overrode a decision, so the override is
--     visible in the admin audit feed (0146) instead of invisible.
--   * behaviour is otherwise unchanged: the admin still adds a rider by email.
--
-- admin_riders_list() (0059:69-78) gains request_generation, so the dashboard
-- can send back the application it decided on.
--
-- Errors stay 0059's shape, P0001 with 'admin_money:<code>': not_admin,
-- not_signed_in, invalid_decision, not_a_rider, request_changed, no_account.
-- Every function here is security definer with search_path pinned.

-- The 2-argument version approves any row by user id and must not stay callable
-- beside the new one. The 3-argument version this branch pushed earlier took a
-- timestamp; the token replaces it, so that signature goes too.
drop function if exists admin_decide_rider(uuid, text);
drop function if exists admin_decide_rider(uuid, text, timestamptz);

create or replace function admin_decide_rider(
  p_user uuid,
  p_decision text,
  p_expected_generation uuid
) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_status text;
  v_generation uuid;
  v_to text;
begin
  perform money_require_admin();
  if p_decision is null or p_decision not in ('approve', 'reject', 'revoke', 'restore') then
    perform money_fail('invalid_decision');
  end if;
  -- No token, no decision: an old or stale screen cannot approve, restore or
  -- revoke a row it did not show.
  if p_expected_generation is null then
    perform money_fail('request_changed');
  end if;

  select ur.status, ur.request_generation into v_status, v_generation
    from user_roles ur
   where ur.user_id = p_user and ur.role = 'rider'
     for update;
  if v_status is null then
    perform money_fail('not_a_rider');
  end if;
  if v_generation is distinct from p_expected_generation then
    perform money_fail('request_changed');
  end if;

  if p_decision = 'revoke' then
    if v_status <> 'approved' then
      perform money_fail('not_a_rider');
    end if;
    update user_roles
       set status = 'revoked', decided_by = auth.uid(), decided_at = now()
     where user_id = p_user and role = 'rider' and status = 'approved';
    -- driver mode goes off at once: no shift, not online
    update riders set is_online = false, current_shift_id = null where user_id = p_user;
    update shifts set ended_at = now() where rider_id = p_user and ended_at is null;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(), 'rider_revoked', 'user_roles', p_user::text,
            jsonb_build_object('status_from', 'approved', 'status_to', 'revoked'));
    return;
  end if;

  -- approve and restore put someone on the board, so the applicant has to be
  -- there: a deleted account cannot be approved back into a role
  if not exists (select 1 from users u where u.id = p_user and u.deleted_at is null) then
    perform money_fail('no_account');
  end if;

  if p_decision = 'restore' then
    if v_status not in ('rejected', 'revoked') then
      perform money_fail('request_changed');
    end if;
    update user_roles
       set status = 'approved', decided_by = auth.uid(), decided_at = now()
     where user_id = p_user and role = 'rider';
    insert into riders (user_id) values (p_user) on conflict do nothing;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(), 'rider_restored', 'user_roles', p_user::text,
            jsonb_build_object('status_from', v_status, 'status_to', 'approved'));
    return;
  end if;

  -- a queue decision: the request must still be the pending one the admin saw
  if v_status <> 'requested' then
    perform money_fail('request_changed');
  end if;
  v_to := case p_decision when 'approve' then 'approved' else 'rejected' end;
  update user_roles
     set status = v_to, decided_by = auth.uid(), decided_at = now()
   where user_id = p_user and role = 'rider' and status = 'requested';
  if p_decision = 'approve' then
    insert into riders (user_id) values (p_user) on conflict do nothing;
  end if;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(),
          case p_decision when 'approve' then 'rider_approved' else 'rider_rejected' end,
          'user_roles', p_user::text,
          jsonb_build_object('status_from', 'requested', 'status_to', v_to,
                             'requested_at', now()));
end $$;

-- Add Rider by email (0059:91-106). Unchanged in what it does; it now leaves a
-- row behind, because it can lift a refusal or a revoke and that was invisible.
create or replace function money_make_rider(p_user uuid, p_vendor uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_before text;
begin
  select ur.status into v_before
    from user_roles ur
   where ur.user_id = p_user and ur.role = 'rider';
  insert into user_roles (user_id, role, status, decided_by, decided_at, request_generation)
  values (p_user, 'rider', 'approved', auth.uid(), now(), gen_random_uuid())
  on conflict (user_id, role) do update
    set status = 'approved', decided_by = auth.uid(), decided_at = now();
  insert into riders (user_id) values (p_user) on conflict do nothing;
  if p_vendor is not null then
    perform admin_link_rider(p_user, p_vendor);
  end if;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(), 'rider_added_by_admin', 'user_roles', p_user::text,
          jsonb_build_object('status_from', coalesce(v_before, 'none'),
                             'status_to', 'approved',
                             'overrode_decision',
                             coalesce(v_before in ('rejected', 'revoked'), false)));
end $$;

-- the queue payload the dashboard decides from, with the token it sends back
create or replace function admin_riders_list() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform money_require_admin();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'user_id', ur.user_id,
      'name', u.display_name,
      'email', u.email,
      'phone', u.phone,
      'status', ur.status,
      'requested_at', ur.requested_at,
      'request_generation', ur.request_generation,
      'vendor_id', r.vendor_id,
      'vendor_name', v.name,
      'is_online', coalesce(r.is_online, false),
      'owes', case when r.user_id is null then 0 else money_balance('rider', ur.user_id) end
    ) order by (ur.status = 'requested') desc, ur.requested_at desc)
    from user_roles ur
    join users u on u.id = ur.user_id and u.deleted_at is null
    left join riders r on r.user_id = ur.user_id
    left join vendors v on v.id = r.vendor_id
    where ur.role = 'rider'), '[]'::jsonb);
end $$;

-- the admin entry point keeps the grant 0059 gave it and the queue keeps its
-- own; the functions refuse everyone else themselves
do $$
declare f text;
begin
  foreach f in array array['admin_decide_rider(uuid, text, uuid)', 'admin_riders_list()'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('grant execute on function %s to authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
end $$;
