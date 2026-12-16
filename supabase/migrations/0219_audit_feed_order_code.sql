-- 0219: the audit row carries the order's code, from the server.
--
-- The dashboard printed a code of its own making: 'MK-' plus the first six
-- characters of the id, which is what order_code did before 0134 and what
-- order_code_legacy still does. 0134 replaced it with 'MK-' || lpad(order_no),
-- so the trail showed MK-FB2150 for an order every other screen calls
-- MK-000323 - and an admin copying that code into the orders search was looking
-- for an order that does not exist.
--
-- The fix is not a better string on the client. A rule the server owns should not
-- be written twice, so the feed carries the code and the page prints what it is
-- given. order_code is STABLE and SECURITY DEFINER (0134), so it answers for any
-- order id through this security_invoker view exactly as it does elsewhere.
--
-- Only a row whose diff names an order gets a code; the pattern guard keeps a
-- non-uuid value from raising on the cast, which settings_history rows would.

create or replace view audit_feed with (security_invoker = true) as
  select 'audit:' || a.id::text as id,
         a.actor_id,
         a.action,
         a.table_name,
         a.row_id,
         a.diff,
         a.at,
         -- the code of the order this row is about, by the server's own rule:
         -- order_code (0134: 'MK-' || lpad(order_no, 6, '0'))
         case when (a.diff ->> 'order_id') ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
              then order_code((a.diff ->> 'order_id')::uuid)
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
  'The admin audit trail: audit_log plus settings_history in the page''s own shape (0146). order_code is the code of the order the row is about, resolved by order_code (0134), so no client re-implements it. Both tables stay admin-only through security_invoker.';

grant select on audit_feed to authenticated;
revoke all on audit_feed from anon;
