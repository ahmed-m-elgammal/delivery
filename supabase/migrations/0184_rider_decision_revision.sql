-- 0184: a decision revision that moves on every transition, so a stale click
-- stays stale, and the last few gaps the third review of #640 found.
--
-- Why the request token is not enough. request_generation (0182) identifies one
-- application, and it is right for linking a request to the audit rows it
-- leaves. It does not move when the admin decides, so a restore or a revoke
-- captured before a decision could still match the row once it returned to an
-- eligible status. user_roles.decision_revision is the identity of the row's
-- current state instead: a uuid that changes on every transition, including Add
-- Rider by email, and the only thing a decision is compared against.
--
-- What else changes here, from the same review:
--   * approve and restore lock the applicant's users row before they check that
--     it is still there, and deleting an account now inactivates its role
--     access, so a decision and a deletion cannot interleave into an approved
--     rider with no account behind it;
--   * Add Rider by email reads the previous status under the same lock the
--     write takes, so the audit row cannot misclassify a concurrent override;
--   * the audit rows a request and a cancel leave carry the generation, and a
--     decision row carries the application's own requested_at and token instead
--     of the moment the decision was made.
--
-- Every function is security definer with search_path pinned to public, pg_temp.

alter table user_roles
  add column if not exists decision_revision uuid not null default gen_random_uuid();

-- The request: the audit row now names the application it wrote.
create or replace function request_rider_role() returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_status text;
  v_decided timestamptz;
  v_after text;
  v_generation uuid;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  if not exists (select 1 from users u where u.id = v_uid and u.deleted_at is null) then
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

-- The cancel: same rule, and its audit row names the application.
create or replace function cancel_rider_request(p_expected_generation uuid) returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_generation uuid;
  v_requested timestamptz;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  select ur.request_generation, ur.requested_at into v_generation, v_requested
    from user_roles ur
   where ur.user_id = v_uid and ur.role = 'rider' and ur.status = 'requested'
     for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:no_request';
  end if;
  if p_expected_generation is null or v_generation is distinct from p_expected_generation then
    raise exception using errcode = 'P0001', message = 'rider:request_changed';
  end if;
  delete from user_roles
   where user_id = v_uid and role = 'rider' and status = 'requested';
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'rider_request_cancelled', 'user_roles', v_uid::text,
          jsonb_build_object('status_from', 'requested', 'requested_at', v_requested,
                             'request_generation', v_generation));
  return 'none';
end $$;

-- the previous signature took the application token; a decision takes the revision
drop function if exists admin_decide_rider(uuid, text, uuid);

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

  -- the applicant's row first: a decision and a deletion take the same lock, so
  -- they cannot interleave into an approved rider with no account behind it
  select u.deleted_at into v_deleted from users u where u.id = p_user for update;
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

-- Add Rider by email: the previous status is read under the same lock the write
-- takes, so the audit row cannot misclassify a concurrent override.
create or replace function money_make_rider(p_user uuid, p_vendor uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_before text;
  v_generation uuid;
  v_new uuid;
begin
  perform 1 from users u where u.id = p_user for update;
  select ur.status, ur.request_generation into v_before, v_generation
    from user_roles ur
   where ur.user_id = p_user and ur.role = 'rider'
     for update;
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
                             'overrode_decision',
                             coalesce(v_before in ('rejected', 'revoked'), false),
                             'request_generation', v_generation,
                             'decision_revision', v_new));
end $$;

-- the queue payload carries the revision a decision names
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
      'decision_revision', ur.decision_revision,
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

-- Deleting an account takes its role access with it. The trigger runs inside the
-- deletion's own transaction, after the users row is locked, so a decision at
-- the same moment is either before it (and the row is revoked here) or after it
-- (and it sees deleted_at set and refuses).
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
  return null;
end $$;

drop trigger if exists users_deleted_revokes_roles on users;
create trigger users_deleted_revokes_roles
  after update of deleted_at on users
  for each row
  when (new.deleted_at is not null and old.deleted_at is null)
  execute function users_deleted_revokes_roles();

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
