-- 0052: vendor menu page, stock switch, live-item edit apply. Runs as the
-- authenticated role. Rolls back, creates no temp tables.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
insert into auth.users (id) values
  ('f4511111-1111-4111-8111-111111111111'),
  ('f4522222-2222-4222-8222-222222222222'),
  ('f4533333-3333-4333-8333-333333333333');
insert into users (id, auth_provider) values
  ('f4511111-1111-4111-8111-111111111111', 'google'),
  ('f4522222-2222-4222-8222-222222222222', 'google'),
  ('f4533333-3333-4333-8333-333333333333', 'google');
insert into user_roles (user_id, role, status) values
  ('f4511111-1111-4111-8111-111111111111', 'admin', 'approved'),
  ('f4522222-2222-4222-8222-222222222222', 'vendor_staff', 'approved'),
  ('f4533333-3333-4333-8333-333333333333', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'restaurant', 'm45-a', '{"en": "A"}', 'active'),
  ('f45bbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'restaurant', 'm45-b', '{"en": "B"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f4522222-2222-4222-8222-222222222222'),
  ('f45bbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'f4533333-3333-4333-8333-333333333333');
insert into items (id, vendor_id, name, sort_order) values
  ('f45a0000-0000-4000-8000-000000000001', 'f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"ar": "أم علي", "en": "Om Ali"}', 1),
  ('f45a0000-0000-4000-8000-000000000002', 'f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"ar": "كباب", "en": "Kebab"}', 2),
  ('f45a0000-0000-4000-8000-000000000003', 'f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Rice"}', 3),
  ('f45b0000-0000-4000-8000-000000000001', 'f45bbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', '{"en": "Other"}', 1);
insert into item_variants (id, item_id, label, price, sort_order) values
  ('f45c0000-0000-4000-8000-000000000001', 'f45a0000-0000-4000-8000-000000000001', '{}', 4000, 1),
  ('f45c0000-0000-4000-8000-000000000002', 'f45a0000-0000-4000-8000-000000000002', '{"en": "Half"}', 7000, 1),
  ('f45c0000-0000-4000-8000-000000000003', 'f45a0000-0000-4000-8000-000000000002', '{"en": "Full"}', 14000, 2),
  ('f45c0000-0000-4000-8000-000000000004', 'f45a0000-0000-4000-8000-000000000003', '{}', 3000, 1),
  ('f45c0000-0000-4000-8000-000000000005', 'f45b0000-0000-4000-8000-000000000001', '{}', 1000, 1);

create or replace function t_fails_045(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_045(text, text) to authenticated;

-- search folds Arabic letter variants and case
select t_assert(menu_search_key('أُم  عَلي') = menu_search_key('ام علي'), 'search key folds alef, marks and spaces');

-- the vendor reads only their own menu, in keyset pages
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f4522222-2222-4222-8222-222222222222"}', false);
select t_assert((select count(*) from vendor_menu_page('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')) = 3, 'own menu has three items');
select t_assert((select max(total) from vendor_menu_page('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', null, null, null, null, 2)) = 3
  and (select count(*) from vendor_menu_page('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', null, null, null, null, 2)) = 2,
  'a page of two still reports the total of three');
select t_assert((select array_agg(id order by sort_order) from vendor_menu_page('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', null, null, 2, 'f45a0000-0000-4000-8000-000000000002', 8))
  = array['f45a0000-0000-4000-8000-000000000003']::uuid[], 'the cursor continues after the last row');
select t_assert((select count(*) from vendor_menu_page('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', null, 'ام علي')) = 1, 'search matches with a bare alef');
select t_assert((select jsonb_array_length(variants) from vendor_menu_page('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', null, 'kebab')) = 2, 'variants come with the item');
select t_assert(t_fails_045($q$select * from vendor_menu_page('f45bbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb')$q$, '42501'), 'another vendor menu is refused');

-- stock switch: own item only
select set_item_availability('f45a0000-0000-4000-8000-000000000001', false);
select t_assert((select not is_available from items where id = 'f45a0000-0000-4000-8000-000000000001'), 'vendor marks own item out');
select t_assert(t_fails_045($q$select set_item_availability('f45b0000-0000-4000-8000-000000000001', false)$q$, '42501'), 'vendor cannot switch another vendor item');
select t_assert(t_fails_045($q$select set_item_availability('f45a0000-0000-4000-8000-000000000001', null)$q$, 'P0001'), 'null is refused');
select t_assert(t_fails_045($q$select set_item_availability('f45a0000-0000-4000-8000-0000000000ff', true)$q$, 'P0001'), 'unknown item is refused');
select t_assert(t_fails_045($q$update item_variants set price = 1 where id = 'f45c0000-0000-4000-8000-000000000001'$q$, '42501')
  or (select price from item_variants where id = 'f45c0000-0000-4000-8000-000000000001') = 4000, 'vendor still cannot write a price directly');

-- price edit queued by the vendor; one pending per item
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f45e0000-0000-4000-8000-000000000001', 'f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f45a0000-0000-4000-8000-000000000002',
   '{"variants": [{"id": "f45c0000-0000-4000-8000-000000000002", "price": 7500}, {"id": "f45c0000-0000-4000-8000-000000000003", "price": 15000}]}',
   'f4522222-2222-4222-8222-222222222222');
select t_assert(t_fails_045($q$insert into item_edits (vendor_id, item_id, proposed, submitted_by) values
  ('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f45a0000-0000-4000-8000-000000000002', '{"is_available": false}', 'f4522222-2222-4222-8222-222222222222')$q$, '23505'),
  'a second pending edit for the same item is refused');
select t_assert((select has_pending_edit from vendor_menu_page('f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', null, 'kebab')), 'the page flags the waiting edit');
select t_assert((select price from item_variants where id = 'f45c0000-0000-4000-8000-000000000002') = 7000, 'queueing changes no live price');
select t_assert(t_fails_045($q$select approve_item_edit('f45e0000-0000-4000-8000-000000000001')$q$, '42501'), 'vendor cannot approve');
reset role;

-- admin approves: both prices change, nothing else
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f4511111-1111-4111-8111-111111111111"}', false);
select approve_item_edit('f45e0000-0000-4000-8000-000000000001');
select t_assert((select array_agg(price order by sort_order) from item_variants where item_id = 'f45a0000-0000-4000-8000-000000000002') = array[7500, 15000]::bigint[], 'approving applies both variant prices');
select t_assert((select count(*) from item_variants where item_id = 'f45a0000-0000-4000-8000-000000000002') = 2, 'no variant added or removed');
select t_assert((select status from item_edits where id = 'f45e0000-0000-4000-8000-000000000001') = 'approved', 'row is approved');

-- bad live edits are refused and change nothing
reset role;
insert into items (id, vendor_id, name, sort_order) values
  ('f45a0000-0000-4000-8000-000000000004', 'f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Soup"}', 4);
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f45e0000-0000-4000-8000-000000000002', 'f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f45a0000-0000-4000-8000-000000000003',
   '{"variants": [{"id": "f45c0000-0000-4000-8000-000000000005", "price": 1}]}', 'f4522222-2222-4222-8222-222222222222'),
  ('f45e0000-0000-4000-8000-000000000003', 'f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f45a0000-0000-4000-8000-000000000001',
   '{"variants": [{"id": "f45c0000-0000-4000-8000-000000000001", "price": 10.5}]}', 'f4522222-2222-4222-8222-222222222222'),
  ('f45e0000-0000-4000-8000-000000000004', 'f45aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f45a0000-0000-4000-8000-000000000004',
   '{}', 'f4522222-2222-4222-8222-222222222222');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f4511111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_045($q$select approve_item_edit('f45e0000-0000-4000-8000-000000000002')$q$, '22023'), 'another item variant is refused');
select t_assert(t_fails_045($q$select approve_item_edit('f45e0000-0000-4000-8000-000000000003')$q$, '22023'), 'fractional piasters are refused');
select t_assert(t_fails_045($q$select approve_item_edit('f45e0000-0000-4000-8000-000000000004')$q$, '22023'), 'an empty live edit is refused');
select t_assert((select price from item_variants where id = 'f45c0000-0000-4000-8000-000000000004') = 3000
  and (select price from item_variants where id = 'f45c0000-0000-4000-8000-000000000001') = 4000, 'refused edits changed nothing');
reset role;
rollback;
