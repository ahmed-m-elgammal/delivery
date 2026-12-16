-- 0195: a vendor's own picture goes straight onto the item, and nothing else
-- does. Holds down: the member writes and clears it, the menu read shows it at
-- once, a picture filed under another vendor is refused, a member of another
-- vendor is refused, an archived item is gone, and no client can write the
-- column without the function. Runs as the authenticated role, rolls back.
-- Ids use the f194 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('f1941111-1111-4111-8111-111111111111'),
  ('f1942222-2222-4222-8222-222222222222'),
  ('f1943333-3333-4333-8333-333333333333');
insert into users (id, auth_provider) values
  ('f1941111-1111-4111-8111-111111111111', 'google'),
  ('f1942222-2222-4222-8222-222222222222', 'google'),
  ('f1943333-3333-4333-8333-333333333333', 'google');
insert into user_roles (user_id, role, status) values
  ('f1942222-2222-4222-8222-222222222222', 'vendor_staff', 'approved'),
  ('f1943333-3333-4333-8333-333333333333', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'restaurant', 'm194-a', '{"en": "A"}', 'active'),
  ('f194bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'restaurant', 'm194-b', '{"en": "B"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f1942222-2222-4222-8222-222222222222'),
  ('f194bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'f1943333-3333-4333-8333-333333333333');
insert into items (id, vendor_id, name, sort_order) values
  ('f194a000-0000-4000-8000-000000000001', 'f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Kebab"}', 1),
  ('f194a000-0000-4000-8000-000000000002', 'f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Gone"}', 2);
update items set deleted_at = now() where id = 'f194a000-0000-4000-8000-000000000002';
insert into item_variants (id, item_id, label, price, sort_order) values
  ('f194c000-0000-4000-8000-000000000001', 'f194a000-0000-4000-8000-000000000001', '{}', 14000, 1);

-- the vendor sets a picture on its own item, and it is live at once
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1942222-2222-4222-8222-222222222222"}', false);
select t_assert(
  set_item_photo('f194a000-0000-4000-8000-000000000001',
                 'menus/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f194d000-0000-4000-8000-000000000001.jpg')
  = 'menus/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f194d000-0000-4000-8000-000000000001.jpg',
  'the function answers the key it wrote');
select t_assert(
  (select image_key from vendor_menu_page('f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f194a000-0000-4000-8000-000000000001')
  = 'menus/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f194d000-0000-4000-8000-000000000001.jpg',
  'the menu read shows the picture with nothing waiting for approval');
select t_assert(
  not (select has_pending_edit from vendor_menu_page('f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
        where id = 'f194a000-0000-4000-8000-000000000001'),
  'setting a picture queues nothing for an admin');

-- a picture filed under another vendor is refused, and the item keeps its own
select t_assert(t_ms($q$select set_item_photo('f194a000-0000-4000-8000-000000000001',
  'menus/f194bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb/f194d000-0000-4000-8000-000000000002.jpg')$q$)
  = 'vendor_item_photo:invalid_key',
  'another vendor''s picture is refused');
select t_assert(t_ms($q$select set_item_photo('f194a000-0000-4000-8000-000000000001',
  'brands/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f194d000-0000-4000-8000-000000000003.jpg')$q$)
  = 'vendor_item_photo:invalid_key',
  'a logo key is not an item picture');
select t_assert(t_ms($q$select set_item_photo('f194a000-0000-4000-8000-000000000001',
  'menus/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/not-a-key.png')$q$)
  = 'vendor_item_photo:invalid_key',
  'a key this gateway could not have written is refused');
select t_assert(
  (select image_key from items where id = 'f194a000-0000-4000-8000-000000000001')
  = 'menus/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f194d000-0000-4000-8000-000000000001.jpg',
  'a refused key left the item as it was');

-- clearing it: null and the empty string both put the placeholder back
select t_assert(set_item_photo('f194a000-0000-4000-8000-000000000001', null) is null,
  'null clears the picture');
select t_assert((select image_key from items where id = 'f194a000-0000-4000-8000-000000000001') is null,
  'the column is empty after a clear');
select set_item_photo('f194a000-0000-4000-8000-000000000001',
  'menus/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f194d000-0000-4000-8000-000000000004.jpg');
select t_assert(set_item_photo('f194a000-0000-4000-8000-000000000001', '  ') is null,
  'blank clears the picture too');

-- a member of another vendor cannot touch this item, and an archived item is gone
select set_config('request.jwt.claims', '{"sub":"f1943333-3333-4333-8333-333333333333"}', false);
select t_assert(t_ms($q$select set_item_photo('f194a000-0000-4000-8000-000000000001',
  'menus/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f194d000-0000-4000-8000-000000000005.jpg')$q$)
  = 'vendor_item_photo:not_your_item',
  'a member of another vendor is refused');
select set_config('request.jwt.claims', '{"sub":"f1942222-2222-4222-8222-222222222222"}', false);
select t_assert(t_ms($q$select set_item_photo('f194a000-0000-4000-8000-000000000002',
  'menus/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f194d000-0000-4000-8000-000000000006.jpg')$q$)
  = 'vendor_item_photo:item_not_found',
  'an archived item takes no picture');
select t_assert(t_ms($q$select set_item_photo('f194ffff-0000-4000-8000-00000000000f', null)$q$)
  = 'vendor_item_photo:item_not_found',
  'an item that does not exist is refused');

-- signed out, and a role that was never granted the function
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_ms($q$select set_item_photo('f194a000-0000-4000-8000-000000000001', null)$q$)
  = 'vendor_item_photo:not_signed_in',
  'a signed-out call is refused');
select t_assert(not has_function_privilege('anon', 'set_item_photo(uuid, text)', 'execute'),
  'anon cannot call it');

-- nothing but the function writes the column: with the suite's blanket grant in
-- force the statement is allowed, and row level security still matches no row,
-- because items has no update policy for a vendor. A direct write changes
-- nothing, which is why set_item_photo is the door (0189 made the same point
-- for vendors.logo_key).
select set_config('request.jwt.claims', '{"sub":"f1942222-2222-4222-8222-222222222222"}', false);
update items set image_key = 'menus/f194aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f194d000-0000-4000-8000-00000000000a.jpg'
 where id = 'f194a000-0000-4000-8000-000000000001';
select t_assert(
  (select image_key from items where id = 'f194a000-0000-4000-8000-000000000001') is null,
  'a direct update cannot set the picture, so the function is the only door');
rollback;
