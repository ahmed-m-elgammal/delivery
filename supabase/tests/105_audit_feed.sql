-- 0146: a settings change shows up in the audit trail.
--
-- The page read audit_log alone, so the settings that price every order were
-- invisible in it. This proves a settings change reaches the same feed as an
-- audit row, in the page's shape, and that a non-admin still reads nothing.
--
-- Every row asserted on here is one this file wrote. settings_history keeps
-- every change the suite ever made, so a lookup by key alone answers with all
-- of them and the file fails on its own history rather than on the view. The
-- change is read back by the id it got, the way 104 reads audit_log.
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

select t_as_authenticated('fe160000-0000-4000-8000-000000000001');

-- what the history holds now, and a commission the settings do not already
-- have: a change to the same number writes no row, and an earlier file may have
-- left 22 behind
create temp table fe16_before as
  select coalesce(max(id), 0) as id,
         coalesce((select value #>> '{}' from settings where key = 'commission_pct'), '') as current
    from settings_history;
create temp table fe16_next as
  select (case when current = '22' then 23 else 22 end) as value from fe16_before;

select update_settings(jsonb_build_object('commission_pct', (select value from fe16_next)));

-- the row that call wrote, and only that one
create temp table fe16_setting as
  select s.id from settings_history s
   where s.key = 'commission_pct'
     and s.changed_by = 'fe160000-0000-4000-8000-000000000001'
     and s.id > (select id from fe16_before)
   order by s.id desc
   limit 1;
grant all on fe16_before, fe16_next, fe16_setting to authenticated;
reset role;

select t_assert((select count(*) from fe16_setting) = 1,
  'update_settings recorded the change, so there is a row to look for');

-- the admin sees both, in the page's shape. Read as the admin, not as the
-- owner: audit_feed is security_invoker, so this is the read the page makes,
-- and the owner's read proves nothing about it (0134 -> 0231).
select t_as_authenticated('fe160000-0000-4000-8000-000000000001');
select t_assert(exists (select 1 from audit_feed
  where action = 'admin_cancel_order' and row_id = 'fe16-order'),
  'an audit row is still in the feed');
select t_assert(exists (select 1 from audit_feed
  where id = 'settings:' || (select id from fe16_setting)::text
    and action = 'settings_changed'
    and table_name = 'settings'
    and row_id = 'commission_pct'
    and actor_id = 'fe160000-0000-4000-8000-000000000001'),
  'a settings change reaches the feed, naming who changed it');
select t_assert((select (diff ->> 'new')::numeric from audit_feed
  where id = 'settings:' || (select id from fe16_setting)::text) = (select value from fe16_next),
  'and carries the value it changed to');
select t_assert((select (diff ->> 'old')::numeric from audit_feed
  where id = 'settings:' || (select id from fe16_setting)::text) = (select current::numeric from fe16_before),
  'with the value it changed from');
select t_assert((select count(*) from audit_feed
  where id = 'settings:' || (select id from fe16_setting)::text) = 1,
  'one change is one row: the union does not repeat it');

-- 0200: a save that leaves the value alone is not a change. update_settings
-- skips one itself; a writer that does not skip is what put a row with the same
-- before and after in the trail, which reads as an edit nobody made.
reset role;
update settings set value = value where key = 'commission_pct';
select t_assert((select count(*) from settings_history
  where key = 'commission_pct' and id > (select id from fe16_before)) = 1,
  'an update that leaves the value alone writes no second row');

-- 0200: a write that does not name an actor records the session that made it,
-- so a settings change never reads as nobody's
select set_config('request.jwt.claims', '{"sub":"fe160000-0000-4000-8000-000000000001"}', false);
update settings
   set value = to_jsonb(case when value = to_jsonb(2600) then 2700 else 2600 end),
       updated_by = null
 where key = 'base_delivery_fee';
select t_assert((select changed_by from settings_history
  where key = 'base_delivery_fee' order by id desc limit 1)
  = 'fe160000-0000-4000-8000-000000000001',
  'a write that names no actor records the session that made it');

-- a customer reads nothing through the view: both tables are admin-only
select t_as_authenticated('fe160000-0000-4000-8000-000000000002');
select t_assert((select count(*) from audit_feed) = 0,
  'a customer reads no audit trail through the feed');
reset role;

-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '2500'::jsonb where key = 'base_delivery_fee';
rollback;
