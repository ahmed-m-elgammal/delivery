-- 0192: an admin invites an admin from the dashboard, and the role lands on the
-- spot.
--
-- Why this file exists. Until today the only way to give anyone the admin role
-- was the do-block in .github/workflows/grant-admin.yml: the database password,
-- a workflow run, and a login that already existed. The dashboard could not do
-- it at all, and the browser must never hold the service_role key that creating
-- a login needs. So the work moved into an edge function
-- (supabase/functions/invite-admin), which verifies the caller is an admin and
-- then asks the database to grant the role.
--
-- What this file adds:
--   * grant_admin(p_user_id, p_decided_by): the one writer of the admin role.
--     It is keyed by the login, never by an address: two logins can share an
--     address (a Google one and an email one), and a grant that picks the oldest
--     row with that address can land on the wrong account. The invite function
--     passes the id GoTrue answered with.
--   * When p_decided_by is given, the caller's own admin role is checked again
--     at write time, in the same statement's transaction, so a caller whose role
--     was revoked a moment ago cannot finish a grant.
--   * grant_admin_by_email(p_email): the Grant admin workflow's path. It resolves
--     the login and calls grant_admin with no decider. Owner only.
--   * admin_admins_list(): what the /admin/admins/ screen shows.
--
-- Who may call the writer: the service role (the invite function) and the
-- database owner (the SQL editor). That guard is the privilege system, not a
-- hand-written test: execute is revoked from public, anon and authenticated, and
-- supabase/tests/192_admin_invite.sql asserts all three. Supabase grants execute
-- on a new public function to anon and authenticated by default, which is why
-- the revokes are written out rather than left to the default.
--
-- The check that the human on the other end is an admin is also made in the edge
-- function, before an invite is sent, on the caller's own token. One notion of
-- admin (role = 'admin' and status = 'approved'), in one place.
--
-- No address rule lives here, and none is added anywhere else. Admins and
-- vendors are staff, not customers: any address is fine.

-- The first draft of this file keyed the writer by address. A database that
-- applied it keeps that overload through create or replace, and a stale body
-- that grants by address is worse than a missing function, so it is dropped here.
drop function if exists grant_admin(text, uuid);

create or replace function grant_admin(p_user_id uuid, p_decided_by uuid default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_was_approved boolean := false;
  v_row jsonb;
begin
  if p_user_id is null then
    raise exception 'grant_admin:user_required' using errcode = 'P0001';
  end if;

  -- The login is the thing being granted, so it has to be there and it has to be
  -- a live account. The invite creates it a moment before this runs (GoTrue
  -- inserts auth.users and 0191's trigger writes the profile row from that).
  if not exists (select 1 from users where id = p_user_id and deleted_at is null) then
    raise exception 'grant_admin:no_login' using errcode = 'P0001';
  end if;

  -- A grant made on someone's behalf re-checks that person, here, at write time.
  -- The edge function checked the caller before it sent the invite; this closes
  -- the window between those two statements.
  if p_decided_by is not null and not exists (
       select 1 from user_roles
        where user_id = p_decided_by and role = 'admin' and status = 'approved') then
    raise exception 'grant_admin:not_admin' using errcode = '42501';
  end if;

  select status = 'approved' into v_was_approved
    from user_roles where user_id = p_user_id and role = 'admin';

  insert into user_roles (user_id, role, status, decided_by, decided_at)
    values (p_user_id, 'admin', 'approved', p_decided_by, now())
  on conflict (user_id, role) do update
     set status = 'approved',
         -- the workflow passes no decider, so it never erases who did it
         decided_by = coalesce(excluded.decided_by, user_roles.decided_by),
         -- an admin who already held the role keeps the date they got it: a
         -- re-invite must not move them to the top of the list as if new
         decided_at = case when user_roles.status = 'approved'
                           then user_roles.decided_at else now() end;

  -- The trace that survives the next grant: decided_by holds only the latest
  -- one, so every grant writes its own audit row, the way 0065, 0119, 0143 and
  -- 0183 record a decision on a role. Append-only (0011).
  insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (p_decided_by, 'admin_granted', 'user_roles', p_user_id::text,
            jsonb_build_object(
              'previous_status', case when v_was_approved then 'approved' else 'none' end,
              'status_to', 'approved',
              'by', case when p_decided_by is null then 'workflow' else 'invite' end));

  select jsonb_build_object(
           'user_id', r.user_id,
           'email', u.email,
           'role', r.role,
           'status', r.status,
           'decided_at', r.decided_at,
           'already_admin', coalesce(v_was_approved, false))
    into v_row
    from user_roles r
    join users u on u.id = r.user_id
   where r.user_id = p_user_id and r.role = 'admin';
  return v_row;
end $$;

revoke execute on function grant_admin(uuid, uuid) from public, anon, authenticated;
grant execute on function grant_admin(uuid, uuid) to service_role;

-- The Grant admin workflow's path: an address from a person, resolved to the one
-- login that holds it, then the same writer. Owner only, so the only way to reach
-- a grant without a decider is the database owner running the workflow.
create or replace function grant_admin_by_email(p_email text)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_id uuid;
begin
  if v_email = '' then
    raise exception 'grant_admin:email_required' using errcode = 'P0001';
  end if;
  select id into v_id
    from users
   where lower(btrim(email)) = v_email and deleted_at is null
   order by created_at
   limit 1;
  if v_id is null then
    raise exception 'grant_admin:no_login' using errcode = 'P0001';
  end if;
  return grant_admin(v_id, null);
end $$;

revoke execute on function grant_admin_by_email(text) from public, anon, authenticated, service_role;

-- The admins screen. Admin only, the same way every other admin_* function in
-- 0055 answers. A deleted account is not an admin to show: its role row is left
-- alone (the audit trail is the point) but the screen does not list a tombstone
-- as an approved admin with no name.
--
-- last_sign_in_at comes from auth.users through to_jsonb: the column is there on
-- a real project and absent from the plain-Postgres test stub, and to_jsonb
-- answers null either way instead of failing the whole list.
create or replace function admin_admins_list()
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'user_id', r.user_id,
             'email', u.email,
             'display_name', u.display_name,
             'status', r.status,
             'requested_at', r.requested_at,
             'decided_at', r.decided_at,
             'last_sign_in_at', to_jsonb(au) ->> 'last_sign_in_at')
           order by r.decided_at desc nulls last, r.requested_at desc)
      from (
        select r.* from user_roles r
         where r.role = 'admin'
         order by r.decided_at desc nulls last, r.requested_at desc
         limit 200) r
      join users u on u.id = r.user_id
      left join auth.users au on au.id = r.user_id
     where u.deleted_at is null), '[]'::jsonb);
end $$;

revoke execute on function admin_admins_list() from public, anon;
grant execute on function admin_admins_list() to authenticated;

-- What the confirmation dialog needs before it promotes an account that already
-- exists: when it was created, and whether it has ever been used. A login that
-- has never been confirmed and never signed in is not the colleague the admin
-- meant, it is an address someone registered first.
create or replace function admin_login_state(p_user_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_row jsonb;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  select jsonb_build_object(
           'created_at', to_jsonb(au) ->> 'created_at',
           'email_confirmed_at', to_jsonb(au) ->> 'email_confirmed_at',
           'last_sign_in_at', to_jsonb(au) ->> 'last_sign_in_at')
    into v_row
    from auth.users au
   where au.id = p_user_id;
  return coalesce(v_row, '{}'::jsonb);
end $$;

revoke execute on function admin_login_state(uuid) from public, anon;
grant execute on function admin_login_state(uuid) to authenticated;

-- The list is one partial scan of the admin rows, and is_admin() already reads
-- the (user_id, role) primary key. This is the index for the list itself.
create index if not exists user_roles_admin_idx
  on user_roles (decided_at desc nulls last, user_id)
  where role = 'admin';
