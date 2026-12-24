-- 0241: a row about an order carries the order's code, however it names the order.
--
-- 0219 and 0231 fill audit_feed.order_code from diff->>'order_id'. Two admin
-- actions never write that key: admin_cancel_order (0199) and
-- admin_assign_rider (0053) name the order in row_id, with the reason and the
-- part count in the diff. So for a cancel - the case the admin screen is asked
-- about, "who cancelled MK-1065" - the trail carried no code at all: nothing to
-- search by and nothing to link to. The row read as a bare table name and a
-- uuid.
--
-- The rule stays the server's, and it stays the same function: audit_order_code
-- (0231), which answers an admin only. What changes is where the id comes from.
-- The diff is read first, exactly as before, so a row that names one order in
-- its detail is never re-attributed to the row it happens to sit on; only a row
-- that says it is about an order (table_name 'orders') and carries a uuid in
-- row_id falls back to that id. The regex guard keeps a non-uuid row_id, such as
-- a settings key, from raising on the cast.
--
-- Everything else about the view is 0231's, verbatim.

create or replace view audit_feed with (security_invoker = true) as
  select 'audit:' || a.id::text as id,
         a.actor_id,
         a.action,
         a.table_name,
         a.row_id,
         a.diff,
         a.at,
         -- the code of the order this row is about: the order its detail names
         -- when there is one, otherwise the order row it is about
         case
           when (a.diff ->> 'order_id') ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
             then audit_order_code((a.diff ->> 'order_id')::uuid)
           when a.table_name = 'orders'
                and a.row_id ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
             then audit_order_code(a.row_id::uuid)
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
  'The admin audit trail: audit_log plus settings_history in the page''s own shape (0146). order_code is the code of the order the row is about - from the order its detail names, or from the order row it is about (0241) - resolved by audit_order_code (0231), so no client re-implements it and no client calls order_code itself. Both tables stay admin-only through security_invoker.';

grant select on audit_feed to authenticated;
revoke all on audit_feed from anon;
