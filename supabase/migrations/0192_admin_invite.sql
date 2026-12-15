-- 0192: an admin invites an admin from the dashboard, and the role lands on
-- the spot.
--
-- Why this file exists. Until today the only way to give anyone the admin role
-- was the do-block in .github/workflows/grant-admin.yml: the database password,
-- a workflow run, and a login that already existed. The dashboard could not do
-- it at all, and the browser must never hold the service_role key that creating
-- a login needs. So the work moved into an edge function
-- (supabase/functions/invite-admin), which verifies the caller is an admin and
-- then asks the database to grant the role.
--
-- What this file adds, and nothing else:
--   * grant_admin(): the one writer of the admin role. The invite function
--     calls it with the service key, and the Grant admin workflow now calls it
--     instead of carrying its own copy of the upsert, so both paths are the
--     same statement. Before this, that do-block was the only writer; it is now
--     a caller of this function.
--   * admin_admins_list(): what the /admin/admins/ screen shows.
--
-- Who may call grant_admin: the service role (the invite function) and the
-- database owner (the Grant admin workflow, and the SQL editor), and nobody
-- else. That guard is the privilege system, not a hand-written test: execute is
-- revoked from public, anon and authenticated below, and supabase/tests/
-- 192_admin_invite.sql asserts all three. Supabase grants execute on a new
-- public function to anon and authenticated by default, which is why the
-- revokes are written out rather than left to the default.
--
-- The check that the human on the other end is an admin is not here: it belongs
-- to the edge function, which asks user_roles the same question is_admin() asks
-- (role = 'admin' and status = 'approved') before it does anything, and refuses
-- everyone else before an invite is sent. One notion of admin, in one place.
--
-- No address rule lives here, and none is added anywhere else. Admins and
-- vendors are staff, not customers: any address is fine. The only thing this
-- function asks of an address is that a login with it exists, which is what the
-- invite just created.

create or replace function grant_admin(p_email text, p_decided_by uuid default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_id uuid;
  v_row jsonb;
begin
  if v_email = '' then
    raise exception 'grant_admin:email_required' using errcode = 'P0001';
  end if;

  -- The login is the thing being granted, so it has to be there. The invite
  -- creates it a moment before this runs (GoTrue inserts auth.users, and 0191's
  -- trigger writes the profile row from that insert), and the Grant admin
  -- workflow documents the same order for a login made by hand.
  select id into v_id
    from users
   where lower(btrim(email)) = v_email
   order by created_at
   limit 1;
  if v_id is null then
    raise exception 'grant_admin:no_login' using errcode = 'P0001';
  end if;

  -- Idempotent: granting twice is one row, and a revoked or rejected admin is
  -- put back to approved rather than left in the old state.
  insert into user_roles (user_id, role, status, decided_by, decided_at)
    values (v_id, 'admin', 'approved', p_decided_by, now())
  on conflict (user_id, role) do update
     set status = 'approved',
         -- the workflow passes no decider, so it never erases who did it
         decided_by = coalesce(excluded.decided_by, user_roles.decided_by),
         decided_at = now();

  select jsonb_build_object(
           'user_id', r.user_id,
           'email', u.email,
           'role', r.role,
           'status', r.status,
           'decided_at', r.decided_at)
    into v_row
    from user_roles r
    join users u on u.id = r.user_id
   where r.user_id = v_id and r.role = 'admin';
  return v_row;
end $$;

revoke execute on function grant_admin(text, uuid) from public, anon, authenticated;
grant execute on function grant_admin(text, uuid) to service_role;

-- The admins screen: who holds the role, and when it was decided. Admin only,
-- the same way every other admin_* function in 0055 answers.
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
             'decided_at', r.decided_at)
           order by r.decided_at desc nulls last, r.requested_at desc)
      from user_roles r
      join users u on u.id = r.user_id
     where r.role = 'admin'), '[]'::jsonb);
end $$;

revoke execute on function admin_admins_list() from public, anon;
grant execute on function admin_admins_list() to authenticated;
