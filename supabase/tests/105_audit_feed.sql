-- 0146: a settings change shows up in the audit trail.
--
-- The page read audit_log alone, so the settings that price every order were
-- invisible in it. This proves a settings change reaches the same feed as an
-- audit row, in the page's shape, and that a non-admin still reads nothing.
-- Runs as the authenticated role. Rolls back. Ids use the fe16 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe160000-0000-4000-8000-000000000001'),
  ('fe160000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe160000-0000-4000-8000-000000000001', 'google', true, 'Admin 16', 'admin16@test.example'),
  ('fe160000-0000-4000-8000-000000000002', 'google', true, 'Customer 16', 'cust16@test.example');
insert into user_roles (user_id, role, status) values
  ('fe160000-0000-4000-8000-000000000001', 'admin', 'approved');

-- one audit row and one settings change, both by the same admin
insert into audit_log (actor_id, action, table_name, row_id, diff) values
  ('fe160000-0000-4000-8000-000000000001', 'admin_cancel_order', 'orders', 'fe16-order',
   '{"reason": "test"}'::jsonb);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe160000-0000-4000-8000-000000000001"}', false);
select update_settings('{"commission_pct": 22}');
reset role;

-- the admin sees both, in the page's shape
select t_assert(exists (select 1 from audit_feed
  where action = 'admin_cancel_order' and row_id = 'fe16-order'),
  'an audit row is still in the feed');
select t_assert(exists (select 1 from audit_feed
  where action = 'settings_changed' and row_id = 'commission_pct'
    and actor_id = 'fe160000-0000-4000-8000-000000000001'),
  'a settings change reaches the feed, naming who changed it');
select t_assert((select (diff ->> 'new')::numeric from audit_feed
  where action = 'settings_changed' and row_id = 'commission_pct') = 22,
  'and carries the value it changed to');
select t_assert((select count(*) from audit_feed
  where id like 'settings:%') >= 1, 'settings rows carry their own id space');

-- a customer reads nothing through the view: both tables are admin-only
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe160000-0000-4000-8000-000000000002"}', false);
select t_assert((select count(*) from audit_feed) = 0,
  'a customer reads no audit trail through the feed');
reset role;

rollback;
