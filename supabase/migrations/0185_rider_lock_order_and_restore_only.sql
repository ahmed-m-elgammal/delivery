-- 0185: one lock order for every rider writer, Add Rider that cannot override a
-- decision, and a deletion that takes the rider off the board.
--
-- The lock order. Two writers touching the same applicant in opposite orders can
-- deadlock, and until now request_rider_role locked user_roles while the admin
-- decision, Add Rider and the deletion trigger locked users first. Every rider
-- writer now takes the applicant's users row first, with FOR NO KEY UPDATE
-- (nothing here changes a key, and the weaker mode leaves foreign-key checks
-- alone), and only then touches user_roles. The address writers (0037, 0086,
-- 0156, 0175) take the same row with FOR UPDATE, which is stronger and therefore
-- conflicts with this one: they are serialised with these writers rather than
-- interleaved, and they take it first too, so no cycle exists.
--
-- Add Rider fails closed on a stopped account. money_make_rider used to upsert
-- 'approved' over a refusal or a revoke, which made a manual add a second, quiet
-- way back that the decision revision could not bind. It now refuses with
-- 'admin_money:use_restore': Restore on the row is the only way back, and it
-- names the revision the admin saw. It also checks deleted_at after taking the
-- lock, so a deleted account cannot be made a rider at all.
--
-- Deleting an account takes the rider off the board in the same transaction:
-- the trigger that revokes role access now also clears is_online and closes any
-- open shift, exactly as an admin revoke does, so a deleted rider cannot sit
-- online holding an open shift.
--
-- Every function here is security definer with search_path pinned to public,
-- pg_temp.

create or replace function request_rider_role() returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_deleted timestamptz;
  v_status text;
  v_decided timestamptz;
  v_after text;
  v_generation uuid;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  -- the applicant's row first, the same order every writer uses
  select u.deleted_at into v_deleted from users u where u.id = v_uid for no key update;
  if not found or v_deleted is not null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  if rider_request_phone(v_uid) is null then
    raise exception using errcode = 'P0001', message = 'rider:no_phone';
  end if;

  select ur.status, ur.decided_at into v_status, v_decided
    from user_roles ur
   where ur.user_id = v_uid and ur.role = 'rider'
     for update;

  if v_status = 'approved' then
    raise exception using errcode = 'P0001', message = 'rider:already_a_rider';
  end if;
  if v_status = 'revoked' then
    raise exception using errcode = 'P0001', message = 'rider:not_eligible';
  end if;
  if v_status = 'requested' then
    return 'requested';
  end if;
  if v_status = 'rejected' and v_decided is not null
     and v_decided > now() - rider_request_cooldown() then
    raise exception using errcode = 'P0001', message = 'rider:request_cooldown';
  end if;

  insert into user_roles (user_id, role, status, requested_at, decided_by, decided_at,
                          request_generation, decision_revision)
  values (v_uid, 'rider', 'requested', now(), null, null,
          gen_random_uuid(), gen_random_uuid())
  on conflict (user_id, role) do update
     set status = 'requested',
         requested_at = now(),
         decided_by = null,
         decided_at = null,
         request_generation = gen_random_uuid(),
         decision_revision = gen_random_uuid()
   where user_roles.status = 'rejected'
     and (user_roles.decided_at is null
          or user_roles.decided_at <= now() - rider_request_cooldown())
  returning status, request_generation into v_after, v_generation;

  if v_after = 'requested' then
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'rider_requested', 'user_roles', v_uid::text,
            jsonb_build_object('status_to', 'requested', 'requested_at', now(),
                               'request_generation', v_generation));
    return 'requested';
  end if;

  select ur.status, ur.decided_at into v_status, v_decided
    from user_roles ur
   where ur.user_id = v_uid and ur.role = 'rider';
  if v_status = 'approved' then
    raise exception using errcode = 'P0001', message = 'rider:already_a_rider';
  end if;
  if v_status = 'requested' then
    return 'requested';
  end if;
  if v_status = 'revoked' then
    raise exception using errcode = 'P0001', message = 'rider:not_eligible';
  end if;
  if v_status = 'rejected' then
    raise exception using errcode = 'P0001', message = 'rider:request_cooldown';
  end if;
  raise exception using errcode = 'P0001', message = 'rider:request_changed';
end $$;

-- the admin decision, with the same lock mode as the rest so one rule covers all
create or replace function admin_decide_rider(
  p_user uuid,
  p_decision text,
  p_expected_revision uuid
) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_status text;
  v_generation uuid;
  v_revision uuid;
  v_requested timestamptz;
  v_deleted timestamptz;
  v_to text;
  v_new uuid;
begin
  perform money_require_admin();
  if p_decision is null or p_decision not in ('approve', 'reject', 'revoke', 'restore') then
    perform money_fail('invalid_decision');
  end if;
  if p_expected_revision is null then
    perform money_fail('request_changed');
  end if;

  select u.deleted_at into v_deleted from users u where u.id = p_user for no key update;
  if not found then
    perform money_fail('no_account');
  end if;

  select ur.status, ur.request_generation, ur.decision_revision, ur.requested_at
    into v_status, v_generation, v_revision, v_requested
    from user_roles ur
   where ur.user_id = p_user and ur.role = 'rider'
     for update;
  if v_status is null then
    perform money_fail('not_a_rider');
  end if;
  if v_revision is distinct from p_expected_revision then
    perform money_fail('request_changed');
  end if;

  if p_decision = 'revoke' then
    if v_status <> 'approved' then
      perform money_fail('not_a_rider');
    end if;
    update user_roles
       set status = 'revoked', decided_by = auth.uid(), decided_at = now(),
           decision_revision = gen_random_uuid()
     where user_id = p_user and role = 'rider' and status = 'approved'
    returning decision_revision into v_new;
    update riders set is_online = false, current_shift_id = null where user_id = p_user;
    update shifts set ended_at = now() where rider_id = p_user and ended_at is null;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(), 'rider_revoked', 'user_roles', p_user::text,
            jsonb_build_object('status_from', 'approved', 'status_to', 'revoked',
                               'request_generation', v_generation,
                               'requested_at', v_requested,
                               'decision_revision', v_new));
    return;
  end if;

  if v_deleted is not null then
    perform money_fail('no_account');
  end if;

  if p_decision = 'restore' then
    if v_status not in ('rejected', 'revoked') then
      perform money_fail('request_changed');
    end if;
    update user_roles
       set status = 'approved', decided_by = auth.uid(), decided_at = now(),
           decision_revision = gen_random_uuid()
     where user_id = p_user and role = 'rider'
    returning decision_revision into v_new;
    insert into riders (user_id) values (p_user) on conflict do nothing;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(), 'rider_restored', 'user_roles', p_user::text,
            jsonb_build_object('status_from', v_status, 'status_to', 'approved',
                               'request_generation', v_generation,
                               'requested_at', v_requested,
                               'decision_revision', v_new));
    return;
  end if;

  if v_status <> 'requested' then
    perform money_fail('request_changed');
  end if;
  v_to := case p_decision when 'approve' then 'approved' else 'rejected' end;
  update user_roles
     set status = v_to, decided_by = auth.uid(), decided_at = now(),
         decision_revision = gen_random_uuid()
   where user_id = p_user and role = 'rider' and status = 'requested'
  returning decision_revision into v_new;
  if p_decision = 'approve' then
    insert into riders (user_id) values (p_user) on conflict do nothing;
  end if;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(),
          case p_decision when 'approve' then 'rider_approved' else 'rider_rejected' end,
          'user_roles', p_user::text,
          jsonb_build_object('status_from', 'requested', 'status_to', v_to,
                             'request_generation', v_generation,
                             'requested_at', v_requested,
                             'decision_revision', v_new));
end $$;

-- Add Rider by email. It cannot override a decision any more: a rejected or a
-- revoked account is refused with 'admin_money:use_restore', because Restore is
-- the way back and it names the revision the admin saw.
create or replace function money_make_rider(p_user uuid, p_vendor uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_before text;
  v_deleted timestamptz;
  v_generation uuid;
  v_new uuid;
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
  values (p_user, 'rider', 'approved', auth.uid(), now(),
          gen_random_uuid(), gen_random_uuid())
  on conflict (user_id, role) do update
    set status = 'approved', decided_by = auth.uid(), decided_at = now(),
        decision_revision = gen_random_uuid()
  returning request_generation, decision_revision into v_generation, v_new;
  insert into riders (user_id) values (p_user) on conflict do nothing;
  if p_vendor is not null then
    perform admin_link_rider(p_user, p_vendor);
  end if;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(), 'rider_added_by_admin', 'user_roles', p_user::text,
          jsonb_build_object('status_from', coalesce(v_before, 'none'),
                             'status_to', 'approved',
                             'request_generation', v_generation,
                             'decision_revision', v_new));
end $$;

-- Deleting an account takes its role access and its place on the board with it.
create or replace function users_deleted_revokes_roles() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update user_roles
     set status = 'revoked', decided_by = null, decided_at = now(),
         decision_revision = gen_random_uuid()
   where user_id = new.id and status in ('requested', 'approved');
  if found then
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (null, 'rider_account_deleted', 'user_roles', new.id::text,
            jsonb_build_object('status_to', 'revoked'));
  end if;
  -- off the board, exactly as an admin revoke leaves a rider
  update riders set is_online = false, current_shift_id = null where user_id = new.id;
  update shifts set ended_at = now() where rider_id = new.id and ended_at is null;
  return null;
end $$;
