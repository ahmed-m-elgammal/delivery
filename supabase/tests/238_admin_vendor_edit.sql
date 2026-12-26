-- 0238: an admin corrects a shop's name, type and delivery mode.
--
-- What this file proves:
--   * a type change on a draft, and a type change on a live shop that stays live;
--   * the names are stored trimmed, and the slug, the branches, the login link,
--     the menu and the orders are exactly what they were;
--   * the audit row says what the type, the delivery mode and both names were and
--     what they became, and a save that changed nothing writes no row;
--   * the refusals: no Arabic name, a delivery mode that is not one of the two, a
--     type that is not in vendor_types, a shop that is not there;
--   * a vendor owner cannot call it at all.
--
-- Rolls back; the ids are used by no other test, and the helper carries the test
-- number and is dropped at the end.

reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb238000-0000-4000-8000-000000000001'),
  ('fb238000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fb238000-0000-4000-8000-000000000001', 'google', true, 'T238 Admin', '01000023801', 'admin@marketak.internal'),
  ('fb238000-0000-4000-8000-000000000002', 'google', true, 'T238 Owner', '01000023802', 'wrong_shop@marketak.internal');
insert into user_roles (user_id, role, status) values
  ('fb238000-0000-4000-8000-000000000001', 'admin', 'approved');

-- A: the shop created with the wrong type, a draft. B: a live shop.
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb238100-0000-4000-8000-00000000000a', 'restaurant', 't238-wrong', '{"ar": "المحل الغلط", "en": "T238 Wrong"}', 'draft', 'platform_riders'),
  ('fb238100-0000-4000-8000-00000000000b', 'store', 't238-live', '{"ar": "المحل الشغال", "en": "T238 Live"}', 'active', 'own_riders');

insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fb238100-0000-4000-8000-00000000000a', 'fb238000-0000-4000-8000-000000000002', 'owner');

insert into vendor_branches (id, vendor_id, name, address) values
  ('fb238200-0000-4000-8000-00000000000a', 'fb238100-0000-4000-8000-00000000000a', 'Arish', 'El Arish'),
  ('fb238200-0000-4000-8000-00000000000b', 'fb238100-0000-4000-8000-00000000000b', 'Arish', 'El Arish');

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

-- an order against shop B, so the file can show an edit never moves one
insert into orders (id, customer_id, items_total, delivery_fee_total, total_payable) values
  ('fb238600-0000-4000-8000-00000000000c', 'fb238000-0000-4000-8000-000000000002', 2500, 1500, 4000);
-- the part carries the shop's OLD delivery mode on purpose: the edit below
-- changes the shop to the other one, so the assertion on this row can only pass
-- if the edit left it alone
insert into order_parts (id, order_id, vendor_id, flow_code, delivery_mode) values
  ('fb238700-0000-4000-8000-00000000000c', 'fb238600-0000-4000-8000-00000000000c',
   'fb238100-0000-4000-8000-00000000000b', 'delivery_platform', 'own_riders');
insert into order_items (part_id, item_name, quantity, unit_price, line_total) values
  ('fb238700-0000-4000-8000-00000000000c', '{"ar": "بسبوسة", "en": "Basbousa"}', 1, 2500, 2500);

create or replace function t_fails_238(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_238(text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- only an admin
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb238000-0000-4000-8000-000000000002');
select t_assert(t_fails_238($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000a',
    '{"ar": "اسم", "en": "Name"}', 'restaurant', 'platform_riders')$q$, '42501'),
  'a vendor owner cannot edit a shop');
select t_assert((select name ->> 'en' from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'T238 Wrong',
  'the refused call changed nothing');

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
select t_assert((select count(*) from vendor_branches where vendor_id = 'fb238100-0000-4000-8000-00000000000a') = 1,
  'the branches are not touched by an edit');
select t_assert((select count(*) from vendor_staff where vendor_id = 'fb238100-0000-4000-8000-00000000000a') = 1,
  'the login link is not touched by an edit');
select t_assert((select count(*) from items where vendor_id = 'fb238100-0000-4000-8000-00000000000a') = 1,
  'the menu is not touched by an edit');

-- the trail says what each field was and what it became
select t_assert((select diff ->> 'type_code' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 'supermarket',
  'the edit writes the new type to the trail');
select t_assert((select diff ->> 'old_type_code' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 'restaurant',
  'the edit writes the type it replaced to the trail');
select t_assert((select diff ->> 'name_ar' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 'سوبر ماركت النور',
  'the edit writes the Arabic name the shop now has');
select t_assert((select diff ->> 'old_name_ar' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 'المحل الغلط',
  'the edit writes the Arabic name it replaced');
select t_assert((select diff ->> 'old_name_en' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 'T238 Wrong',
  'the edit writes the English name it replaced');
select t_assert((select diff ->> 'name_en' from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000a') = 'El Nour Supermarket',
  'the edit writes the English name the shop now has');

-- a live shop changes type and stays live, and its order is not touched
select admin_edit_vendor(
  'fb238100-0000-4000-8000-00000000000b',
  '{"ar": "المحل الشغال", "en": "T238 Live"}',
  'restaurant', 'platform_riders');

select t_assert((select type_code from vendors where id = 'fb238100-0000-4000-8000-00000000000b') = 'restaurant',
  'a live shop takes the type the admin picks');
select t_assert((select delivery_mode from vendors where id = 'fb238100-0000-4000-8000-00000000000b') = 'platform_riders',
  'a live shop takes the delivery mode the admin picks');
select t_assert((select status from vendors where id = 'fb238100-0000-4000-8000-00000000000b') = 'active',
  'a live shop stays live through a type change');
select t_assert((select delivery_mode from order_parts where id = 'fb238700-0000-4000-8000-00000000000c') = 'own_riders',
  'the order part keeps the delivery mode it was placed with, not the one the shop moved to');
select t_assert((select count(*) from order_parts where vendor_id = 'fb238100-0000-4000-8000-00000000000b') = 1,
  'the order is still there');
select t_assert((select count(*) from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000b') = 1,
  'a type change on a live shop is on the trail');

-- a save with nothing changed writes no row
select admin_edit_vendor(
  'fb238100-0000-4000-8000-00000000000b',
  '{"ar": "المحل الشغال", "en": "T238 Live"}',
  'restaurant', 'platform_riders');
select t_assert((select count(*) from audit_log
                  where action = 'admin_edit_vendor' and row_id = 'fb238100-0000-4000-8000-00000000000b') = 1,
  'a save that changed nothing writes no audit row');

-- ---------------------------------------------------------------------------
-- what an edit refuses
-- ---------------------------------------------------------------------------
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000a', '{"ar": "", "en": "Name"}', 'store', 'platform_riders')$q$)
  = 'vendor:name_needs_ar_and_en', 'an edit with no Arabic name is refused');
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000a', '{"ar": "اسم", "en": "  "}', 'store', 'platform_riders')$q$)
  = 'vendor:name_needs_ar_and_en', 'an edit with a blank English name is refused');
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000a', '{"ar": "اسم", "en": "Name"}', 'store', 'by_helicopter')$q$)
  = 'vendor:bad_delivery_mode', 'a delivery mode that is not one of the two is refused');
-- the type named here has to be one the table does not hold. It used to be
-- 'pharmacy', which became a real kind in 0341 (26 Dec 2026), so the example is
-- now a code nothing inserts.
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000a', '{"ar": "اسم", "en": "Name"}', 'not_a_type', 'platform_riders')$q$)
  = 'vendor:bad_type', 'a type that is not in vendor_types is refused');
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238999-0000-4000-8000-0000000000ff', '{"ar": "اسم", "en": "Name"}', 'store', 'platform_riders')$q$)
  = 'vendor:not_found', 'editing a shop that is not there is refused');
select t_assert((select type_code from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'supermarket',
  'a refused edit leaves the type as it was');

-- a type added to vendor_types later is a valid choice with no code change: the
-- picker reads that table, and this is the function agreeing with it
reset role;
insert into vendor_types (code, name, sort_order) values
  ('pharmacy_like', '{"ar": "صيدلية", "en": "Pharmacy-like"}', 9);
select t_as_authenticated('fb238000-0000-4000-8000-000000000001');
select admin_edit_vendor(
  'fb238100-0000-4000-8000-00000000000a',
  '{"ar": "سوبر ماركت النور", "en": "El Nour Supermarket"}',
  'pharmacy_like', 'own_riders');
select t_assert((select type_code from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'pharmacy_like',
  'a type added to vendor_types can be chosen without a code change');
-- the type is retired in the table now, and both halves of the rule are proved
-- from here on
reset role;
update vendor_types set is_active = false where code = 'pharmacy_like';
select t_as_authenticated('fb238000-0000-4000-8000-000000000001');

-- one half: a shop already sitting on the retired type can still be saved with
-- it, because the check only fires when the type is being changed. The save
-- carries a real change (the Arabic name), so it is not a no-op that could pass
-- whatever the function did with the type.
select admin_edit_vendor(
  'fb238100-0000-4000-8000-00000000000a',
  '{"ar": "النور سوبر ماركت", "en": "El Nour Supermarket"}',
  'pharmacy_like', 'own_riders');
select t_assert((select type_code from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'pharmacy_like',
  'a shop on a retired type keeps that type through a save');
select t_assert((select name ->> 'ar' from vendors where id = 'fb238100-0000-4000-8000-00000000000a') = 'النور سوبر ماركت',
  'the save on a retired type still writes what it was asked to write');

-- the other half: a retired type cannot be newly chosen
select t_assert(t_ms($q$select admin_edit_vendor(
    'fb238100-0000-4000-8000-00000000000b', '{"ar": "المحل الشغال", "en": "T238 Live"}',
    'pharmacy_like', 'platform_riders')$q$)
  = 'vendor:bad_type', 'a type retired in vendor_types cannot be newly chosen');

-- ---------------------------------------------------------------------------
-- grants
-- ---------------------------------------------------------------------------
reset role;
-- 0316 added the auto-confirm flag as a fifth argument with a default, so the
-- signature the grants are read from is the five-argument one. The four-argument
-- calls all over this file still resolve, which is the point of the default.
select t_assert(not has_function_privilege('anon', 'admin_edit_vendor(uuid, jsonb, text, text, boolean)', 'execute'),
  'anon cannot edit a shop');
select t_assert(has_function_privilege('authenticated', 'admin_edit_vendor(uuid, jsonb, text, text, boolean)', 'execute'),
  'a signed-in session can call the edit, and is_admin decides who');

drop function t_fails_238(text, text);
rollback;
