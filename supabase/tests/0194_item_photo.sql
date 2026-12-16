-- 0194: the menu read names the picture an item has and the one a waiting
-- proposal would give it or take away; an admin's approval is what writes
-- items.image_key; a picture filed under another vendor is refused; and the
-- item photo allowance counts, refuses past its ceiling and does not charge for
-- a refusal. Runs as the authenticated role, rolls back. Ids use the f193 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('f1931111-1111-4111-8111-111111111111'),
  ('f1932222-2222-4222-8222-222222222222'),
  ('f1933333-3333-4333-8333-333333333333');
insert into users (id, auth_provider) values
  ('f1931111-1111-4111-8111-111111111111', 'google'),
  ('f1932222-2222-4222-8222-222222222222', 'google'),
  ('f1933333-3333-4333-8333-333333333333', 'google');
insert into user_roles (user_id, role, status) values
  ('f1931111-1111-4111-8111-111111111111', 'admin', 'approved'),
  ('f1932222-2222-4222-8222-222222222222', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'restaurant', 'm193-a', '{"en": "A"}', 'active'),
  ('f193bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'restaurant', 'm193-b', '{"en": "B"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f1932222-2222-4222-8222-222222222222');
insert into items (id, vendor_id, name, sort_order, image_key) values
  ('f193a000-0000-4000-8000-000000000001', 'f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Kebab"}', 1, null),
  ('f193a000-0000-4000-8000-000000000002', 'f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Kofta"}', 2,
   'menus/f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f193c000-0000-4000-8000-000000000001.jpg'),
  ('f193a000-0000-4000-8000-000000000003', 'f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"en": "Rice"}', 3, null);
insert into item_variants (id, item_id, label, price, sort_order) values
  ('f193c000-0000-4000-8000-000000000011', 'f193a000-0000-4000-8000-000000000001', '{}', 14000, 1),
  ('f193c000-0000-4000-8000-000000000012', 'f193a000-0000-4000-8000-000000000002', '{}', 9000, 1),
  ('f193c000-0000-4000-8000-000000000013', 'f193a000-0000-4000-8000-000000000003', '{}', 3000, 1);

-- the sqlstate of a statement, for the one refusal that is not a P0001
create or replace function t_state_0194(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate;
end $f$;
grant execute on function t_state_0194(text) to authenticated;

-- the vendor photographs one dish and queues it on the item
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1932222-2222-4222-8222-222222222222"}', false);
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f193ed00-0000-4000-8000-000000000001', 'f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   'f193a000-0000-4000-8000-000000000001',
   '{"photo_ref": "menus/f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f193c000-0000-4000-8000-000000000002.jpg"}',
   'f1932222-2222-4222-8222-222222222222');

select t_assert(
  (select pending_photo_key from vendor_menu_page('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f193a000-0000-4000-8000-000000000001')
  = 'menus/f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f193c000-0000-4000-8000-000000000002.jpg',
  'the menu read names the picture the waiting proposal would set');
select t_assert(
  (select image_key from vendor_menu_page('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f193a000-0000-4000-8000-000000000001') is null,
  'the item still has no picture while the proposal waits');
select t_assert(
  not (select pending_photo_removed from vendor_menu_page('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
        where id = 'f193a000-0000-4000-8000-000000000001'),
  'a proposal that sets a picture is not a removal');
select t_assert(
  (select image_key from vendor_menu_page('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f193a000-0000-4000-8000-000000000002')
  = 'menus/f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f193c000-0000-4000-8000-000000000001.jpg',
  'an item with its own picture reads it');
select t_assert(
  (select pending_photo_key from vendor_menu_page('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f193a000-0000-4000-8000-000000000002') is null,
  'an item with nothing waiting names no proposed picture');
reset role;

-- an admin approves it: the picture is the item's own from then on
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1931111-1111-4111-8111-111111111111"}', false);
select approve_item_edit('f193ed00-0000-4000-8000-000000000001');
reset role;
select t_assert(
  (select image_key from items where id = 'f193a000-0000-4000-8000-000000000001')
  = 'menus/f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f193c000-0000-4000-8000-000000000002.jpg',
  'approval writes the picture onto the item');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1932222-2222-4222-8222-222222222222"}', false);
select t_assert(
  (select pending_photo_key from vendor_menu_page('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f193a000-0000-4000-8000-000000000001') is null,
  'after approval nothing is waiting');

-- and taking one away waits for the same approval
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f193ed00-0000-4000-8000-000000000002', 'f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   'f193a000-0000-4000-8000-000000000002', '{"photo_ref": null}', 'f1932222-2222-4222-8222-222222222222');
select t_assert(
  (select pending_photo_removed from vendor_menu_page('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f193a000-0000-4000-8000-000000000002'),
  'a waiting removal says so');
select t_assert(
  (select image_key from vendor_menu_page('f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')
    where id = 'f193a000-0000-4000-8000-000000000002')
  = 'menus/f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/f193c000-0000-4000-8000-000000000001.jpg',
  'the live picture stays until the removal is approved');
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1931111-1111-4111-8111-111111111111"}', false);
select approve_item_edit('f193ed00-0000-4000-8000-000000000002');
reset role;
select t_assert(
  (select image_key from items where id = 'f193a000-0000-4000-8000-000000000002') is null,
  'approval takes the picture away');

-- a key filed under another vendor is refused when it would land on the item
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1932222-2222-4222-8222-222222222222"}', false);
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f193ed00-0000-4000-8000-000000000003', 'f193aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   'f193a000-0000-4000-8000-000000000003',
   '{"photo_ref": "menus/f193bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb/f193c000-0000-4000-8000-000000000003.jpg"}',
   'f1932222-2222-4222-8222-222222222222');
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1931111-1111-4111-8111-111111111111"}', false);
select t_assert(t_state_0194($q$select approve_item_edit('f193ed00-0000-4000-8000-000000000003')$q$) = '22023',
  'another vendor''s picture is refused, and the item keeps none');
reset role;
select t_assert(
  (select image_key from items where id = 'f193a000-0000-4000-8000-000000000003') is null,
  'the refused proposal wrote nothing');

-- the allowance: its own ceiling, its own day, and a refusal that costs nothing
update settings set value = '2'::jsonb where key = 'item_photos_per_day';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f1932222-2222-4222-8222-222222222222"}', false);
select t_assert((item_photo_reserve_upload() ->> 'allowed') = 'true', 'the first picture is allowed');
select t_assert((item_photo_reserve_upload() ->> 'used')::int = 2, 'the second picture counts as two');
select t_assert((item_photo_reserve_upload() ->> 'ceiling')::int = 2, 'the ceiling comes from the setting');
select t_assert((item_photo_reserve_upload() ->> 'allowed') = 'false', 'past the ceiling the upload is refused');
select t_assert((item_photo_reserve_upload() ->> 'used')::int = 2, 'a refusal does not count as an upload');
-- the branding allowance is a different day: a spent picture day does not lock
-- the logo, and the logo's own ceiling is untouched by any of this
select t_assert((branding_reserve_upload() ->> 'allowed') = 'true',
  'the item photo day is not the branding day');
reset role;
select t_assert(
  (select uploads from item_photo_uploads where account = 'f1932222-2222-4222-8222-222222222222') = 2,
  'the stored count is the ceiling, not the attempts');
set role authenticated;

-- another account has its own day
select set_config('request.jwt.claims', '{"sub":"f1933333-3333-4333-8333-333333333333"}', false);
select t_assert((item_photo_reserve_upload() ->> 'allowed') = 'true', 'another account has its own allowance');

-- signed out, and a role that was never granted the function
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_ms($q$select item_photo_reserve_upload()$q$) = 'item_photo_upload:not_signed_in',
  'a signed-out call is refused');
select t_assert(not has_function_privilege('anon', 'item_photo_reserve_upload()', 'execute'),
  'anon cannot call it');
select set_config('request.jwt.claims', '{"sub":"f1932222-2222-4222-8222-222222222222"}', false);
select t_assert((select count(*) from item_photo_uploads) = 0,
  'a client select answers no rows, though the function counted two');

-- the setting goes back to what the seed holds, so nothing after this file leans
-- on a ceiling of two
reset role;
update settings set value = '60'::jsonb where key = 'item_photos_per_day';
drop function t_state_0194(text);
rollback;
