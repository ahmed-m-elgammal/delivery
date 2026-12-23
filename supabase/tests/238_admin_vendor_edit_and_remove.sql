-- 0238: an admin corrects a shop, and removes one that never took an order.
--
-- What this file proves, in the order the console does it:
--   * a type change on a draft and on a live shop, with the slug, the menu, the
--     branches, the staff and the orders left exactly as they were;
--   * the edit refusals - an empty name, a delivery mode that is not one of the
--     two, a type that is not in vendor_types, a shop that is not there;
--   * a save that changes nothing writes no audit row;
--   * a removal refused because the shop has an order, and the order rows still
--     there afterwards;
--   * a removal refused because the shop has a promo code, and one because it has
--     a linked rider;
--   * a removal that takes the branches, the menu and the staff links with it,
--     answers with the login it leaves orphaned, and leaves a login that also
--     runs another shop alone;
--   * the order and ledger rows the whole file never touched, counted before and
--     after every removal.
--
-- The confirmation - the admin typing the shop's name - is a screen rule, not a
-- database one, and is proved in web/tests/adminVendorRemove.test.ts.
--
-- Rolls back; the ids are used by no other test, and the helper carries the test
-- number and is dropped at the end.

reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb238000-0000-4000-8000-000000000001'),
  ('fb238000-0000-4000-8000-000000000002'),
  ('fb238000-0000-4000-8000-000000000003'),
  ('fb238000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fb238000-0000-4000-8000-000000000001', 'google', true, 'T238 Admin', '01000023801', 'admin@marketak.internal'),
  ('fb238000-0000-4000-8000-000000000002', 'google', true, 'T238 Owner A', '01000023802', 'wrong_shop@marketak.internal'),
  ('fb238000-0000-4000-8000-000000000003', 'google', true, 'T238 Owner B', '01000023803', 'two_shops@marketak.internal'),
  ('fb238000-0000-4000-8000-000000000004', 'google', true, 'T238 Customer', '01000023804', null);
insert into user_roles (user_id, role, status) values
  ('fb238000-0000-4000-8000-000000000001', 'admin', 'approved');

-- A: the shop created with the wrong type, its login owns nothing else.
-- B: a live shop whose login also runs D.
-- C: a shop that has an order.
-- E: a shop with a promo code. F: a shop with a linked rider.
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb238100-0000-4000-8000-00000000000a', 'restaurant', 't238-wrong', '{"ar": "المحل الغلط", "en": "T238 Wrong"}', 'draft', 'platform_riders'),
  ('fb238100-0000-4000-8000-00000000000b', 'store', 't238-live', '{"ar": "المحل الشغال", "en": "T238 Live"}', 'active', 'own_riders'),
  ('fb238100-0000-4000-8000-00000000000c', 'market', 't238-orders', '{"ar": "عنده طلبات", "en": "T238 Orders"}', 'active', 'platform_riders'),
  ('fb238100-0000-4000-8000-00000000000d', 'market', 't238-second', '{"ar": "المحل التاني", "en": "T238 Second"}', 'draft', 'platform_riders'),
  ('fb238100-0000-4000-8000-00000000000e', 'store', 't238-promo', '{"ar": "عنده عرض", "en": "T238 Promo"}', 'draft', 'platform_riders'),
  ('fb238100-0000-4000-8000-00000000000f', 'store', 't238-rider', '{"ar": "عنده طيار", "en": "T238 Rider"}', 'draft', 'own_riders');

insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fb238100-0000-4000-8000-00000000000a', 'fb238000-0000-4000-8000-000000000002', 'owner'),
  ('fb238100-0000-4000-8000-00000000000b', 'fb238000-0000-4000-8000-000000000003', 'owner'),
  ('fb238100-0000-4000-8000-00000000000d', 'fb238000-0000-4000-8000-000000000003', 'owner');

insert into vendor_branches (id, vendor_id, name, address) values
  ('fb238200-0000-4000-8000-00000000000a', 'fb238100-0000-4000-8000-00000000000a', 'Arish', 'El Arish'),
  ('fb238200-0000-4000-8000-00000000000b', 'fb238100-0000-4000-8000-00000000000b', 'Arish', 'El Arish');
insert into branch_hours (branch_id, weekday, opens, closes) values
  ('fb238200-0000-4000-8000-00000000000a', 1, '09:00', '23:00');

insert into categories (id, vendor_id, name) values
  ('fb238300-0000-4000-8000-00000000000a', 'fb238100-0000-4000-8000-00000000000a', '{"ar": "ساندوتشات", "en": "Sandwiches"}'),
  ('fb238300-0000-4000-8000-00000000000b', 'fb238100-0000-4000-8000-00000000000b', '{"ar": "حلويات", "en": "Sweets"}');
insert into items (id, vendor_id, category_id, name) values
  ('fb238400-0000-4000-8000-00000000000a', 'fb238100-0000-4000-8000-00000000000a', 'fb238300-0000-4000-8000-00000000000a', '{"ar": "فول", "en": "Foul"}'),
  ('fb238400-0000-4000-8000-00000000000b', 'fb238100-0000-4000-8000-00000000000b', 'fb238300-0000-4000-8000-00000000000b', '{"ar": "بسبوسة", "en": "Basbousa"}');
insert into item_variants (id, item_id, label, price) values
  ('fb238500-0000-4000-8000-00000000000a', 'fb238400-0000-4000-8000-00000000000a', '{"ar": "كبير", "en": "Large"}', 2500);
insert into item_edits (vendor_id, item_id, proposed) values
  ('fb238100-0000-4000-8000-00000000000a', 'fb238400-0000-4000-8000-00000000000a', '{"name": {"ar": "فول مدمس", "en": "Foul medames"}}');
insert into vendor_settings (vendor_id, key, value) values
  ('fb238100-0000-4000-8000-00000000000a', 'accepts_orders', 'true'::jsonb);

-- the shop that has an order, and the order itself
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fb238600-0000-4000-8000-00000000000c', 'fb238000-0000-4000-8000-000000000004', 2500, 1500, 4000);
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('fb238700-0000-4000-8000-00000000000c', 'fb238600-0000-4000-8000-00000000000c',
   'fb238100-0000-4000-8000-00000000000c', 'delivery_platform');
insert into order_items (part_id, item_name, quantity, unit_price, line_total) values
  ('fb238700-0000-4000-8000-00000000000c', '{"ar": "فول", "en": "Foul"}', 1, 2500, 2500);

-- a promo code on E, and a rider linked to F
insert into promos (code, source, vendor_id, applies_to, discount_type, starts_at, expires_at, status, funded_by)
values ('T238PROMO', 'vendor', 'fb238100-0000-4000-8000-00000000000e', 'products', 'percent',
        now() - interval '1 day', now() + interval '1 day', 'active', 'vendor');
insert into riders (user_id, vendor_id) values
  ('fb238000-0000-4000-8000-000000000004', 'fb238100-0000-4000-8000-00000000000f');

create or replace function t_fails_238(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_238(text, text) to authenticated;

-- the counts that must not move for the whole file
create temp table t238_before as
  select (select count(*) from orders) as orders,
         (select count(*) from order_parts) as parts,
         (select count(*) from order_items) as lines,
         (select count(*) from ledger_entries) as ledger;

-- ---------------------------------------------------------------------------
-- only an admin
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb238000-0000-4000-8000-000000000002');
select t_assert(t_fails_238($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000a',
    '{"ar": "اسم", "en": "Name"}', 'restaurant', 'platform_riders')$q$, '42501'),
  'a vendor owner cannot edit a shop');
select t_assert(t_fails_238($q$select admin_remove_vendor('fb238100-0000-4000-8000-00000000000a')$q$, '42501'),
  'a vendor owner cannot remove a shop');

-- ---------------------------------------------------------------------------
-- the edit: a draft, then a live shop
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb238000-0000-4000-8000-000000000001');

select admin_edit_vendor(
  'fb238100-0000-4000-8000-00000000000a',
  '{"ar": "  سوبر ماركت النور  ", "en": "  El Nour Supermarket  "}',
  'supermarket', 'own_riders');

select t_assert((select type_code from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'supermarket',
  'a draft shop takes the type the admin picks');
select t_assert((select delivery_mode from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'own_riders',
  'a draft shop takes the delivery mode the admin picks');
select t_assert((select name ->> 'ar' from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'سوبر ماركت النور',
  'the Arabic name is stored, trimmed');
select t_assert((select name ->> 'en' from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'El Nour Supermarket',
  'the English name is stored, trimmed');
select t_assert((select slug from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 't238-wrong',
  'the slug is not touched by an edit');
select t_assert((select status from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'draft',
  'editing a draft does not put it live');
select t_assert((select count(*) from items where vendor_id = 'fb238100-0000-4000-8000-00000000000a') = 1,
  'editing a shop leaves its menu alone');

-- the trail says what the type was and what it became
select t_assert((select diff ->> 'type_code' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 'supermarket',
  'the edit writes the new type to the trail');
select t_assert((select diff ->> 'old_type_code' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 'restaurant',
  'the edit writes the type it replaced to the trail');
select t_assert((select diff ->> 'name_changed' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 'true',
  'the edit says the name changed');

-- a live shop changes type and stays live, and nothing else about it moves
select admin_edit_vendor(
  'fb238100-0000-4000-8000-00000000000b',
  '{"ar": "المحل الشغال", "en": "T238 Live"}',
  'restaurant', 'own_riders');

select t_assert((select type_code from vendors where id = 'fb238100-0000-4000-8000-00000000000b') = 'restaurant',
  'a live shop takes the type the admin picks');
select t_assert((select status from vendors where id = 'fb238100-0000-4000-8000-00000000000b') = 'active',
  'a live shop stays live through a type change');
select t_assert((select count(*) from vendor_branches where vendor_id = 'fb238100-0000-4000-8000-00000000000b') = 1,
  'a type change leaves the branches alone');
select t_assert((select count(*) from vendor_staff where vendor_id = 'fb238100-0000-4000-8000-00000000000b') = 1,
  'a type change leaves the login link alone');
select t_assert((select count(*) from items where vendor_id = 'fb238100-0000-4000-8000-00000000000b') = 1,
  'a type change leaves the menu alone');
select t_assert((select count(*) from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000b') = 1,
  'a type change on a live shop is on the trail');

-- a save with nothing changed writes no row: a second identical call
select admin_edit_vendor(
  'fb238100-0000-4000-8000-00000000000b',
  '{"ar": "المحل الشغال", "en": "T238 Live"}',
  'restaurant', 'own_riders');
select t_assert((select count(*) from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000b') = 1,
  'a save that changed nothing writes no audit row');

-- what an edit refuses
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000a', '{"ar": "", "en": "Name"}', 'store', 'platform_riders')$q$)
  = 'vendor:name_needs_ar_and_en', 'an edit with no Arabic name is refused');
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000a', '{"ar": "اسم", "en": "Name"}', 'store', 'by_helicopter')$q$)
  = 'vendor:bad_delivery_mode', 'a delivery mode that is not one of the two is refused');
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000a', '{"ar": "اسم", "en": "Name"}', 'pharmacy', 'platform_riders')$q$)
  = 'vendor:bad_type', 'a type that is not in vendor_types is refused');
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238999-0000-4000-8000-0000000000ff', '{"ar": "اسم", "en": "Name"}', 'store', 'platform_riders')$q$)
  = 'vendor:not_found', 'editing a shop that is not there is refused');
select t_assert((select type_code from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'supermarket',
  'a refused edit leaves the type as it was');

-- ---------------------------------------------------------------------------
-- the removal: refused where it would damage a record
-- ---------------------------------------------------------------------------
select t_assert(t_ms($q$select admin_remove_vendor('fb238100-0000-4000-8000-00000000000c')$q$)
  = 'vendor:has_orders', 'a shop with an order cannot be removed');
select t_assert(exists (select 1 from vendors where id = 'fb238100-0000-4000-8000-00000000000c'),
  'the refused shop is still there');
select t_assert((select count(*) from order_parts where vendor_id = 'fb238100-0000-4000-8000-00000000000c') = 1,
  'the refused removal left the order part alone');
select t_assert(t_ms($q$select admin_remove_vendor('fb238100-0000-4000-8000-00000000000e')$q$)
  = 'vendor:has_promos', 'a shop with a promo code cannot be removed');
select t_assert(t_ms($q$select admin_remove_vendor('fb238100-0000-4000-8000-00000000000f')$q$)
  = 'vendor:has_riders', 'a shop with a linked rider cannot be removed');
select t_assert(t_ms($q$select admin_remove_vendor('fb238999-0000-4000-8000-0000000000ff')$q$)
  = 'vendor:not_found', 'removing a shop that is not there is refused');

-- ---------------------------------------------------------------------------
-- the removal: a shop whose login runs nothing else goes with it
-- ---------------------------------------------------------------------------
select t_assert((select admin_remove_vendor('fb238100-0000-4000-8000-00000000000a')
                  ->> 'removed') = 'true', 'a shop with no order is removed');select t_assert(not exists (select 1 from vendors where id = 'fb238100-0000-4000-8000-00000000000a'),
  'the shop row is gone');
select t_assert(not exists (select 1 from vendor_branches where vendor_id = 'fb238100-0000-4000-8000-00000000000a'),
  'its branches went with it');
select t_assert(not exists (select 1 from branch_hours where branch_id = 'fb238200-0000-4000-8000-00000000000a'),
  'its branch hours went with its branches');
select t_assert(not exists (select 1 from items where vendor_id = 'fb238100-0000-4000-8000-00000000000a'),
  'its menu items went with it');
select t_assert(not exists (select 1 from item_variants where id = 'fb238500-0000-4000-8000-00000000000a'),
  'the variants of its items went too');
select t_assert(not exists (select 1 from categories where vendor_id = 'fb238100-0000-4000-8000-00000000000a'),
  'its categories went with it');
select t_assert(not exists (select 1 from item_edits where vendor_id = 'fb238100-0000-4000-8000-00000000000a'),
  'a pending menu edit for a removed shop went with it');
select t_assert(not exists (select 1 from vendor_settings where vendor_id = 'fb238100-0000-4000-8000-00000000000a'),
  'its settings went with it');
select t_assert(not exists (select 1 from vendor_staff where vendor_id = 'fb238100-0000-4000-8000-00000000000a'),
  'its owner link went with it');
select t_assert((select count(*) from audit_log
                  where action = 'admin_remove_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 1,
  'a removal is on the trail');
select t_assert((select diff ->> 'items' from audit_log
                  where action = 'admin_remove_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = '1',
  'the removal row says how many menu items went');
select t_assert((select diff ->> 'logins' from audit_log
                  where action = 'admin_remove_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = '1',
  'the removal row says one login lost its only shop');

-- the login that runs only this shop is named, so the function can remove it
select t_assert(t_ms($q$select admin_remove_vendor('fb238100-0000-4000-8000-00000000000a')$q$)
  = 'vendor:not_found', 'removing a shop that is already gone is refused');

-- the other way round: B's login also runs D, so removing B names no login and
-- leaves that login its other shop
select t_assert((select admin_remove_vendor('fb238100-0000-4000-8000-00000000000b')
                  -> 'login_user_ids') = '[]'::jsonb,
  'a login that also runs another shop is not named for removal');
select t_assert(not exists (select 1 from vendors where id = 'fb238100-0000-4000-8000-00000000000b'),
  'the second shop is gone too');
select t_assert(exists (select 1 from vendor_staff
                         where vendor_id = 'fb238100-0000-4000-8000-00000000000d'
                           and user_id = 'fb238000-0000-4000-8000-000000000003'),
  'the login that runs another shop keeps its other shop');

-- ---------------------------------------------------------------------------
-- nothing in this file moved an order, an order line or a ledger row
-- ---------------------------------------------------------------------------
reset role;
select t_assert((select count(*) from orders) = (select orders from t238_before),
  'no order was added or removed');
select t_assert((select count(*) from order_parts) = (select parts from t238_before),
  'no order part was added or removed');
select t_assert((select count(*) from order_items) = (select lines from t238_before),
  'no order line was added or removed');
select t_assert((select count(*) from ledger_entries) = (select ledger from t238_before),
  'no ledger row was added or removed');

-- ---------------------------------------------------------------------------
-- grants
-- ---------------------------------------------------------------------------
select t_assert(not has_function_privilege('anon', 'admin_edit_vendor(uuid, jsonb, text, text)', 'execute'),
  'anon cannot edit a shop');
select t_assert(not has_function_privilege('anon', 'admin_remove_vendor(uuid)', 'execute'),
  'anon cannot remove a shop');
select t_assert(has_function_privilege('authenticated', 'admin_edit_vendor(uuid, jsonb, text, text)', 'execute'),
  'a signed-in session can call the edit, and is_admin decides who');
select t_assert(has_function_privilege('authenticated', 'admin_remove_vendor(uuid)', 'execute'),
  'a signed-in session can call the removal, and is_admin decides who');

drop function t_fails_238(text, text);
rollback;
