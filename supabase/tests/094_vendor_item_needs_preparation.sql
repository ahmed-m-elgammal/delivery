-- 0118: the vendor says which products need preparation (rules-v1 Q48).
-- The flag reaches the menu screens through vendor_menu_page, and a change to
-- it rides the item_edits approval queue like a rename. Runs as the
-- authenticated role. Rolls back, creates no temp tables. Ids use the fd94 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd940000-0000-4000-8000-000000000001'),
  ('fd940000-0000-4000-8000-000000000002'),
  ('fd940000-0000-4000-8000-000000000003');
insert into users (id, auth_provider) values
  ('fd940000-0000-4000-8000-000000000001', 'google'),
  ('fd940000-0000-4000-8000-000000000002', 'google'),
  ('fd940000-0000-4000-8000-000000000003', 'google');
insert into user_roles (user_id, role, status) values
  ('fd940000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fd940000-0000-4000-8000-000000000002', 'vendor_staff', 'approved'),
  ('fd940000-0000-4000-8000-000000000003', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fd94a000-0000-4000-8000-00000000000a', 'market', 'np94-a', '{"en": "A"}', 'active'),
  ('fd94a000-0000-4000-8000-00000000000b', 'market', 'np94-b', '{"en": "B"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('fd94a000-0000-4000-8000-00000000000a', 'fd940000-0000-4000-8000-000000000002'),
  ('fd94a000-0000-4000-8000-00000000000b', 'fd940000-0000-4000-8000-000000000003');
-- one cooked dish (the default: needs preparation) and one sealed bottle
insert into items (id, vendor_id, name, sort_order) values
  ('fd94b000-0000-4000-8000-000000000001', 'fd94a000-0000-4000-8000-00000000000a', '{"ar": "كشري", "en": "Koshari"}', 1),
  ('fd94b000-0000-4000-8000-000000000002', 'fd94a000-0000-4000-8000-00000000000a', '{"ar": "مياه", "en": "Water"}', 2),
  ('fd94b000-0000-4000-8000-000000000003', 'fd94a000-0000-4000-8000-00000000000b', '{"en": "Other"}', 1);
insert into item_variants (id, item_id, label, price, sort_order) values
  ('fd94c000-0000-4000-8000-000000000001', 'fd94b000-0000-4000-8000-000000000001', '{}', 5000, 1),
  ('fd94c000-0000-4000-8000-000000000002', 'fd94b000-0000-4000-8000-000000000002', '{}', 500, 1),
  ('fd94c000-0000-4000-8000-000000000003', 'fd94b000-0000-4000-8000-000000000003', '{}', 100, 1);

create or replace function t_fails_094(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_094(text, text) to authenticated;

-- the menu page carries the flag, and every item starts as "needs preparation"
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd940000-0000-4000-8000-000000000002"}', false);
select t_assert((select needs_preparation from vendor_menu_page('fd94a000-0000-4000-8000-00000000000a')
                  where name ->> 'en' = 'Water'),
  'a new item defaults to needing preparation (0004), and the page says so');
select t_assert((select count(*) from vendor_menu_page('fd94a000-0000-4000-8000-00000000000a')
                  where needs_preparation) = 2,
  'the page returns the flag for every row');

-- the vendor queues the switch for the sealed bottle; nothing goes live yet
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('fd94d000-0000-4000-8000-000000000001', 'fd94a000-0000-4000-8000-00000000000a',
   'fd94b000-0000-4000-8000-000000000002', '{"needs_preparation": false}',
   'fd940000-0000-4000-8000-000000000002');
select t_assert((select needs_preparation from items where id = 'fd94b000-0000-4000-8000-000000000002'),
  'queueing the switch changes no live row');
select t_assert((select has_pending_edit from vendor_menu_page('fd94a000-0000-4000-8000-00000000000a')
                  where id = 'fd94b000-0000-4000-8000-000000000002'),
  'the page flags the waiting edit');
select t_assert(t_fails_094($q$select approve_item_edit('fd94d000-0000-4000-8000-000000000001')$q$, '42501'),
  'a vendor cannot approve their own switch');
reset role;

-- the admin approves: the live flag changes, and only it
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd940000-0000-4000-8000-000000000001"}', false);
select approve_item_edit('fd94d000-0000-4000-8000-000000000001');
select t_assert(not (select needs_preparation from items where id = 'fd94b000-0000-4000-8000-000000000002'),
  'approving turns the switch off on the live item');
select t_assert((select needs_preparation from items where id = 'fd94b000-0000-4000-8000-000000000001'),
  'the other item keeps its own answer');
select t_assert((select status from item_edits where id = 'fd94d000-0000-4000-8000-000000000001') = 'approved',
  'the queue row is approved');
reset role;

-- a switch and a rename in one proposal both land
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('fd94d000-0000-4000-8000-000000000002', 'fd94a000-0000-4000-8000-00000000000a',
   'fd94b000-0000-4000-8000-000000000001',
   '{"name": {"en": "Koshari box"}, "needs_preparation": false}',
   'fd940000-0000-4000-8000-000000000002');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd940000-0000-4000-8000-000000000001"}', false);
select approve_item_edit('fd94d000-0000-4000-8000-000000000002');
select t_assert((select name ->> 'en' from items where id = 'fd94b000-0000-4000-8000-000000000001') = 'Koshari box'
  and not (select needs_preparation from items where id = 'fd94b000-0000-4000-8000-000000000001'),
  'one approval applies the name and the switch together');
reset role;

-- a switch that is not true or false is refused, and changes nothing
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('fd94d000-0000-4000-8000-000000000003', 'fd94a000-0000-4000-8000-00000000000a',
   'fd94b000-0000-4000-8000-000000000002', '{"needs_preparation": "no"}',
   'fd940000-0000-4000-8000-000000000002');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd940000-0000-4000-8000-000000000001"}', false);
select t_assert(t_fails_094($q$select approve_item_edit('fd94d000-0000-4000-8000-000000000003')$q$, '22023'),
  'a switch that is not a boolean is refused');
select t_assert(not (select needs_preparation from items where id = 'fd94b000-0000-4000-8000-000000000002'),
  'the refused proposal changed nothing');
select t_assert(t_fails_094($q$select approve_item_edit('fd94d000-0000-4000-8000-000000000004')$q$, 'P0002'),
  'an unknown queue row is refused');
reset role;
rollback;
