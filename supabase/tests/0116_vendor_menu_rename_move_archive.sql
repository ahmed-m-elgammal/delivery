-- 0116: rename, move and archive a live menu item, through the same approval
-- queue as a price change. Authenticated role, rolls back, no temp tables.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
insert into auth.users (id) values
  ('f1161111-1111-4111-8111-111111111111'),
  ('f1162222-2222-4222-8222-222222222222'),
  ('f1163333-3333-4333-8333-333333333333'),
  ('f1164444-4444-4444-8444-444444444444');
insert into users (id, auth_provider) values
  ('f1161111-1111-4111-8111-111111111111', 'google'),
  ('f1162222-2222-4222-8222-222222222222', 'google'),
  ('f1163333-3333-4333-8333-333333333333', 'google'),
  ('f1164444-4444-4444-8444-444444444444', 'google');
insert into user_roles (user_id, role, status) values
  ('f1161111-1111-4111-8111-111111111111', 'admin', 'approved'),
  ('f1162222-2222-4222-8222-222222222222', 'vendor_staff', 'approved'),
  ('f1163333-3333-4333-8333-333333333333', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'restaurant', 'm116-a', '{"en": "A"}', 'active'),
  ('f116bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'restaurant', 'm116-b', '{"en": "B"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f1162222-2222-4222-8222-222222222222'),
  ('f116bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'f1163333-3333-4333-8333-333333333333');
insert into categories (id, vendor_id, name, sort_order, is_active) values
  ('f116ca00-0000-4000-8000-000000000001', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Grills"}', 1, true),
  ('f116ca00-0000-4000-8000-000000000002', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Sides"}', 2, true),
  ('f116ca00-0000-4000-8000-000000000003', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Retired"}', 3, false),
  ('f116cb00-0000-4000-8000-000000000001', 'f116bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', '{"en": "Other"}', 1, true);
insert into items (id, vendor_id, category_id, name, sort_order) values
  ('f116a000-0000-4000-8000-000000000001', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116ca00-0000-4000-8000-000000000001', '{"ar": "كباب", "en": "Kebab"}', 1),
  ('f116a000-0000-4000-8000-000000000002', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116ca00-0000-4000-8000-000000000001', '{"en": "Kofta"}', 2),
  ('f116a000-0000-4000-8000-000000000003', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116ca00-0000-4000-8000-000000000001', '{"en": "Keep"}', 3),
  ('f116b000-0000-4000-8000-000000000001', 'f116bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'f116cb00-0000-4000-8000-000000000001', '{"en": "Other"}', 1),
  ('f116b000-0000-4000-8000-000000000002', 'f116bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'f116cb00-0000-4000-8000-000000000001', '{"en": "Kofta plate"}', 2);
insert into item_variants (id, item_id, label, price, sort_order) values
  ('f116c000-0000-4000-8000-000000000001', 'f116a000-0000-4000-8000-000000000001', '{}', 14000, 1),
  ('f116c000-0000-4000-8000-000000000002', 'f116a000-0000-4000-8000-000000000002', '{}', 9000, 1),
  ('f116c000-0000-4000-8000-000000000003', 'f116a000-0000-4000-8000-000000000003', '{}', 5000, 1),
  ('f116c000-0000-4000-8000-000000000004', 'f116b000-0000-4000-8000-000000000001', '{}', 1000, 1),
  ('f116c000-0000-4000-8000-000000000005', 'f116b000-0000-4000-8000-000000000002', '{}', 6000, 1);
-- a past order for the kebab: the line carries its own name snapshot
insert into orders (settings_snapshot, id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('{"commission_pct":20}', 'f116e000-0000-4000-8000-000000000001',
   'f1164444-4444-4444-8444-444444444444', 14000, 2500, 16500);
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, commission_pct) values
  ('f116e100-0000-4000-8000-000000000001', 'f116e000-0000-4000-8000-000000000001',
   'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'delivery_platform', 14000, 20);
insert into order_items (id, part_id, item_id, item_name, quantity, unit_price, line_total) values
  ('f116e200-0000-4000-8000-000000000001', 'f116e100-0000-4000-8000-000000000001',
   'f116a000-0000-4000-8000-000000000001', '{"ar": "كباب", "en": "Kebab"}', 1, 14000, 14000);

create or replace function t_fails_0116(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_0116(text, text) to authenticated;

-- the vendor queues all three; nothing is live yet
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1162222-2222-4222-8222-222222222222"}', false);
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f116ed00-0000-4000-8000-000000000001', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000001',
   '{"name": {"ar": "كباب مشوي", "en": " Grilled kebab "}, "category_id": "f116ca00-0000-4000-8000-000000000002"}',
   'f1162222-2222-4222-8222-222222222222'),
  ('f116ed00-0000-4000-8000-000000000002', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000002',
   '{"archive": true}', 'f1162222-2222-4222-8222-222222222222');
select t_assert((select name ->> 'en' from items where id = 'f116a000-0000-4000-8000-000000000001') = 'Kebab'
  and (select category_id from items where id = 'f116a000-0000-4000-8000-000000000001') = 'f116ca00-0000-4000-8000-000000000001'
  and (select deleted_at is null from items where id = 'f116a000-0000-4000-8000-000000000002'),
  'queueing changes nothing live');
select t_assert(t_fails_0116($q$select approve_item_edit('f116ed00-0000-4000-8000-000000000001')$q$, '42501'), 'vendor cannot approve a rename');
select t_assert(t_fails_0116($q$update items set name = '{"en":"X"}' where id = 'f116a000-0000-4000-8000-000000000001'$q$, '42501')
  or (select name ->> 'en' from items where id = 'f116a000-0000-4000-8000-000000000001') = 'Kebab', 'vendor cannot write a name directly');
select t_assert(t_fails_0116($q$update items set deleted_at = now() where id = 'f116a000-0000-4000-8000-000000000003'$q$, '42501')
  or (select deleted_at is null from items where id = 'f116a000-0000-4000-8000-000000000003'), 'vendor cannot archive directly');
select t_assert(t_fails_0116($q$insert into item_edits (vendor_id, item_id, proposed, submitted_by) values
  ('f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000001', '{"archive": true}', 'f1162222-2222-4222-8222-222222222222')$q$, '23505'),
  'a second pending edit for the same item is refused');
reset role;

-- admin approves: renamed and moved
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select approve_item_edit('f116ed00-0000-4000-8000-000000000001');
select t_assert((select name from items where id = 'f116a000-0000-4000-8000-000000000001') = '{"ar": "كباب مشوي", "en": "Grilled kebab"}'::jsonb, 'approving renames, trimmed');
select t_assert((select category_id from items where id = 'f116a000-0000-4000-8000-000000000001') = 'f116ca00-0000-4000-8000-000000000002', 'approving moves the category');
select t_assert((select price from item_variants where id = 'f116c000-0000-4000-8000-000000000001') = 14000, 'a rename leaves the price alone');

-- admin approves the archive: gone from the menu and from customers
select approve_item_edit('f116ed00-0000-4000-8000-000000000002');
reset role;
select t_assert((select deleted_at is not null from items where id = 'f116a000-0000-4000-8000-000000000002'), 'approving archives, not deletes');
select t_assert((select count(*) from items where id = 'f116a000-0000-4000-8000-000000000002') = 1
  and (select count(*) from item_variants where item_id = 'f116a000-0000-4000-8000-000000000002') = 1, 'the archived row and its size are kept');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1162222-2222-4222-8222-222222222222"}', false);
select t_assert((select count(*) from vendor_menu_page('f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')) = 2, 'the active menu no longer lists the archived item');
select t_assert(not exists (select 1 from vendor_menu_page('f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') where id = 'f116a000-0000-4000-8000-000000000002'), 'archived item absent from the vendor page');
select set_config('request.jwt.claims', '{"sub":"f1164444-4444-4444-8444-444444444444"}', false);
select t_assert((select count(*) from items where id = 'f116a000-0000-4000-8000-000000000002') = 0, 'a customer cannot read the archived item');
select t_assert((select count(*) from items where id = 'f116a000-0000-4000-8000-000000000003') = 1, 'a customer still reads a live item');
select t_assert(not exists (select 1 from search_dishes('kofta', false, 50) where item_id = 'f116a000-0000-4000-8000-000000000002'),
  'the archived item is not in dish search');
select t_assert(exists (select 1 from search_dishes('kofta', false, 50) where item_id = 'f116b000-0000-4000-8000-000000000002'),
  'another vendor live item with the same word still is: the search works, the archive is what hides it');
reset role;
select t_assert((select not available from place_order_lines('[{"variant_id":"f116c000-0000-4000-8000-000000000002","quantity":1}]'::jsonb)),
  'an archived item cannot be ordered');
select t_assert((select available from place_order_lines('[{"variant_id":"f116c000-0000-4000-8000-000000000003","quantity":1}]'::jsonb)),
  'a live item still can');

-- every existing order keeps showing what was ordered, renamed or archived
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1164444-4444-4444-8444-444444444444"}', false);
select t_assert((select item_name ->> 'en' from order_items where id = 'f116e200-0000-4000-8000-000000000001') = 'Kebab',
  'the customer still reads the order line under the name ordered, after a rename');
reset role;
select t_assert((select item_id from order_items where id = 'f116e200-0000-4000-8000-000000000001') = 'f116a000-0000-4000-8000-000000000001', 'the order line still points at its item');
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f116ed00-0000-4000-8000-000000000003', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000001',
   '{"archive": true}', 'f1162222-2222-4222-8222-222222222222');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select approve_item_edit('f116ed00-0000-4000-8000-000000000003');
reset role;
select t_assert((select count(*) from order_items where item_id = 'f116a000-0000-4000-8000-000000000001') = 1
  and (select deleted_at is not null from items where id = 'f116a000-0000-4000-8000-000000000001'), 'archiving an item that was ordered keeps the order line');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1164444-4444-4444-8444-444444444444"}', false);
select t_assert((select item_name ->> 'en' from order_items where id = 'f116e200-0000-4000-8000-000000000001') = 'Kebab'
  and (select line_total from order_items where id = 'f116e200-0000-4000-8000-000000000001') = 14000,
  'the customer still reads the archived item on their past order');
reset role;

-- bad live edits are refused and change nothing (each is closed after its check,
-- because only one edit per item can be pending)
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f116ed00-0000-4000-8000-000000000004', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000003', '{"name": {"en": "   "}}', 'f1162222-2222-4222-8222-222222222222');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_0116($q$select approve_item_edit('f116ed00-0000-4000-8000-000000000004')$q$, '22023'), 'a blank name is refused');
select t_assert((select status from item_edits where id = 'f116ed00-0000-4000-8000-000000000004') = 'pending', 'the refused edit is still pending');
reset role;
update item_edits set status = 'rejected' where id = 'f116ed00-0000-4000-8000-000000000004';
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f116ed00-0000-4000-8000-000000000005', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000003', '{"name": {"en": 5}}', 'f1162222-2222-4222-8222-222222222222');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_0116($q$select approve_item_edit('f116ed00-0000-4000-8000-000000000005')$q$, '22023'), 'a non-text name is refused');
select t_assert((select status from item_edits where id = 'f116ed00-0000-4000-8000-000000000005') = 'pending', 'the refused edit is still pending');
reset role;
update item_edits set status = 'rejected' where id = 'f116ed00-0000-4000-8000-000000000005';
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f116ed00-0000-4000-8000-000000000006', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000003', '{"category_id": "f116cb00-0000-4000-8000-000000000001"}', 'f1162222-2222-4222-8222-222222222222');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_0116($q$select approve_item_edit('f116ed00-0000-4000-8000-000000000006')$q$, '22023'), 'another vendor category is refused');
select t_assert((select status from item_edits where id = 'f116ed00-0000-4000-8000-000000000006') = 'pending', 'the refused edit is still pending');
reset role;
update item_edits set status = 'rejected' where id = 'f116ed00-0000-4000-8000-000000000006';
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f116ed00-0000-4000-8000-000000000007', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000003', '{"category_id": "f116ca00-0000-4000-8000-000000000003"}', 'f1162222-2222-4222-8222-222222222222');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_0116($q$select approve_item_edit('f116ed00-0000-4000-8000-000000000007')$q$, '22023'), 'an inactive category is refused');
select t_assert((select status from item_edits where id = 'f116ed00-0000-4000-8000-000000000007') = 'pending', 'the refused edit is still pending');
reset role;
update item_edits set status = 'rejected' where id = 'f116ed00-0000-4000-8000-000000000007';
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f116ed00-0000-4000-8000-000000000008', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000003', '{"archive": true, "name": {"en": "Z"}}', 'f1162222-2222-4222-8222-222222222222');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_0116($q$select approve_item_edit('f116ed00-0000-4000-8000-000000000008')$q$, '22023'), 'archive mixed with another change is refused');
select t_assert((select status from item_edits where id = 'f116ed00-0000-4000-8000-000000000008') = 'pending', 'the refused edit is still pending');
reset role;
update item_edits set status = 'rejected' where id = 'f116ed00-0000-4000-8000-000000000008';
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f116ed00-0000-4000-8000-000000000009', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000003', '{"archive": false}', 'f1162222-2222-4222-8222-222222222222');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_0116($q$select approve_item_edit('f116ed00-0000-4000-8000-000000000009')$q$, '22023'), 'archive false is refused');
select t_assert((select status from item_edits where id = 'f116ed00-0000-4000-8000-000000000009') = 'pending', 'the refused edit is still pending');
reset role;
update item_edits set status = 'rejected' where id = 'f116ed00-0000-4000-8000-000000000009';
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f116ed00-0000-4000-8000-00000000000a', 'f116aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f116a000-0000-4000-8000-000000000003', '{"category_id": "nope"}', 'f1162222-2222-4222-8222-222222222222');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_0116($q$select approve_item_edit('f116ed00-0000-4000-8000-00000000000a')$q$, '22023'), 'a malformed category id is refused');
select t_assert((select status from item_edits where id = 'f116ed00-0000-4000-8000-00000000000a') = 'pending', 'the refused edit is still pending');
reset role;
update item_edits set status = 'rejected' where id = 'f116ed00-0000-4000-8000-00000000000a';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1161111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_0116($q$select approve_item_edit('f116ed00-0000-4000-8000-000000000003')$q$, 'P0001'), 'an approved edit cannot be approved twice');
reset role;
select t_assert((select name ->> 'en' from items where id = 'f116a000-0000-4000-8000-000000000003') = 'Keep'
  and (select category_id from items where id = 'f116a000-0000-4000-8000-000000000003') = 'f116ca00-0000-4000-8000-000000000001'
  and (select deleted_at is null from items where id = 'f116a000-0000-4000-8000-000000000003'), 'refused edits changed nothing');
rollback;
