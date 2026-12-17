-- 0231: the audit trail's order code is readable by the admin who reads the trail.
--
-- 0219 put order_code() into audit_feed so the page prints the server's code
-- instead of rebuilding one on the client. audit_feed is security_invoker, so
-- the function is called as the caller - and 0134 revoked order_code(uuid) from
-- public and anon and granted it to nobody, on purpose: it reads a row, and a
-- client that could call it could probe order ids with it. The result is that
-- the invoker has no EXECUTE at all, and PostgREST answers every read of the
-- feed with
--   42501 permission denied for function order_code
-- for an admin exactly as for anyone else. The dashboard words a 42501 as
-- "Only an admin can read the audit log", so a signed-in admin is told they are
-- not an admin and the whole trail is unreadable.
--
-- Verified on marketak-dashboard (signed in as the fixture admin) before this
-- migration: reading audit_feed with order_code answered 403 42501 permission
-- denied for function order_code, and the same read without that column
-- answered 200 with real rows. The role was never the problem: the same session
-- is an approved admin and reads audit_log directly.
--
-- The revoke stays. What changes is the door: audit_order_code() is SECURITY
-- DEFINER, answers a code only when the caller is an admin (is_admin()), and is
-- the one function in this path authenticated may execute. A non-admin calling
-- it gets null rather than a code, so 0134's reason for closing order_code() is
-- untouched. Which rows exist at all is still decided by row level security on
-- audit_log and settings_history through the invoker view.

create or replace function audit_order_code(p_order_id uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select case when is_admin() then order_code(p_order_id) end
$$;

comment on function audit_order_code(uuid) is
  'The order code an audit row is about, for an admin only: 0219 needs it inside the security_invoker audit_feed view, and order_code() itself stays closed to clients (0134, test 0134).';

revoke execute on function audit_order_code(uuid) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function audit_order_code(uuid) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function audit_order_code(uuid) to authenticated;
  end if;
end $$;

create or replace view audit_feed with (security_invoker = true) as
  select 'audit:' || a.id::text as id,
         a.actor_id,
         a.action,
         a.table_name,
         a.row_id,
         a.diff,
         a.at,
         -- the code of the order this row is about, by the server's own rule:
         -- order_code (0134: 'MK-' || lpad(order_no, 6, '0')), through the
         -- admin-gated door this migration adds
         case when (a.diff ->> 'order_id') ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
              then audit_order_code((a.diff ->> 'order_id')::uuid)
         end as order_code
    from audit_log a
  union all
  select 'settings:' || h.id::text as id,
         h.changed_by as actor_id,
         'settings_changed' as action,
         'settings' as table_name,
         h.key as row_id,
         jsonb_build_object('old', h.old_value, 'new', h.new_value) as diff,
         h.at,
         null::text as order_code
    from settings_history h;

comment on view audit_feed is
  'The admin audit trail: audit_log plus settings_history in the page''s own shape (0146). order_code is the code of the order the row is about, resolved by order_code (0134) through audit_order_code (0231), so no client re-implements it and no client calls order_code itself. Both tables stay admin-only through security_invoker.';

grant select on audit_feed to authenticated;
revoke all on audit_feed from anon;
