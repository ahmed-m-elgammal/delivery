-- 111: the menu read names the section a pending move is sending an item to,
-- and says nothing about a section when the pending edit is not a move.
-- Authenticated role, rolls back, no temp tables.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
insert into auth.users (id) values
  ('f1521111-1111-4111-8111-111111111111'),
  ('f1522222-2222-4222-8222-222222222222');
insert into users (id, auth_provider) values
  ('f1521111-1111-4111-8111-111111111111', 'google'),
  ('f1522222-2222-4222-8222-222222222222', 'google');
insert into user_roles (user_id, role, status) values
  ('f1521111-1111-4111-8111-111111111111', 'admin', 'approved'),
  ('f1522222-2222-4222-8222-222222222222', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'restaurant', 'm152-a', '{"en": "A"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f1522222-2222-4222-8222-222222222222');
insert into categories (id, vendor_id, name, sort_order, is_active) values
  ('f152ca00-0000-4000-8000-000000000001', 'f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Grills"}', 1, true),
  ('f152ca00-0000-4000-8000-000000000002', 'f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Sides"}', 2, true);
insert into items (id, vendor_id, category_id, name, sort_order) values
  ('f152a000-0000-4000-8000-000000000001', 'f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f152ca00-0000-4000-8000-000000000001', '{"en": "Kebab"}', 1),
  ('f152a000-0000-4000-8000-000000000002', 'f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f152ca00-0000-4000-8000-000000000001', '{"en": "Kofta"}', 2),
  ('f152a000-0000-4000-8000-000000000003', 'f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f152ca00-0000-4000-8000-000000000001', '{"en": "Rice"}', 3);
insert into item_variants (id, item_id, label, price, sort_order) values
  ('f152c000-0000-4000-8000-000000000001', 'f152a000-0000-4000-8000-000000000001', '{}', 14000, 1),
  ('f152c000-0000-4000-8000-000000000002', 'f152a000-0000-4000-8000-000000000002', '{}', 9000, 1),
  ('f152c000-0000-4000-8000-000000000003', 'f152a000-0000-4000-8000-000000000003', '{}', 3000, 1);

-- the vendor queues a move for Kebab, a price change for Kofta, and a proposal
-- whose category id is not one (the shape a bad client could send)
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1522222-2222-4222-8222-222222222222"}', false);
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f152ed00-0000-4000-8000-000000000001', 'f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f152a000-0000-4000-8000-000000000001',
   '{"category_id": "f152ca00-0000-4000-8000-000000000002"}', 'f1522222-2222-4222-8222-222222222222'),
  ('f152ed00-0000-4000-8000-000000000002', 'f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f152a000-0000-4000-8000-000000000002',
   '{"variants": [{"id": "f152c000-0000-4000-8000-000000000002", "price": 9500}]}', 'f1522222-2222-4222-8222-222222222222'),
  ('f152ed00-0000-4000-8000-000000000003', 'f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f152a000-0000-4000-8000-000000000003',
   '{"category_id": "nope"}', 'f1522222-2222-4222-8222-222222222222');

select t_assert(
  (select pending_category_id from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f152a000-0000-4000-8000-000000000001') = 'f152ca00-0000-4000-8000-000000000002',
  'a waiting move names the section it is going to');
select t_assert(
  (select category_id from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f152a000-0000-4000-8000-000000000001') = 'f152ca00-0000-4000-8000-000000000001',
  'the item still reads in the section customers see while the move waits');
select t_assert(
  (select has_pending_edit from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f152a000-0000-4000-8000-000000000001'),
  'a waiting move is still a pending edit');
select t_assert(
  (select pending_category_id from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f152a000-0000-4000-8000-000000000002') is null,
  'a waiting price change names no section');
select t_assert(
  (select pending_category_id from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f152a000-0000-4000-8000-000000000003') is null,
  'a proposal whose category id is not one names no section, and the read does not fail');
select t_assert(
  (select count(*) from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')) = 3,
  'the malformed proposal is still an item on the page');
select t_assert(
  (select count(*) from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f152ca00-0000-4000-8000-000000000002')) = 0,
  'nothing is listed under the target section before the move is approved');
reset role;

-- an admin approves the move: the item lands in the target, nothing is pending
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1521111-1111-4111-8111-111111111111"}', false);
select approve_item_edit('f152ed00-0000-4000-8000-000000000001');
reset role;
select t_assert(
  (select category_id from items where id = 'f152a000-0000-4000-8000-000000000001') = 'f152ca00-0000-4000-8000-000000000002',
  'approval moves the item to the section it was sent to');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1522222-2222-4222-8222-222222222222"}', false);
select t_assert(
  (select pending_category_id from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f152a000-0000-4000-8000-000000000001') is null,
  'after approval the read names no pending section');
select t_assert(
  not (select has_pending_edit from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
        where id = 'f152a000-0000-4000-8000-000000000001'),
  'after approval the item is no longer waiting');
select t_assert(
  (select count(*) from vendor_menu_page('f152aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f152ca00-0000-4000-8000-000000000002')) = 1,
  'the item is listed under its new section');
reset role;
rollback;
