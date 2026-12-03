-- review item 4: catalog tables hide draft-vendor rows and soft-deleted
-- items from everyone but the vendor's staff and admins
insert into auth.users (id) values ('8fb00000-0000-4000-8000-000000000001');
insert into users (id, auth_provider) values
  ('8fb00000-0000-4000-8000-000000000001', 'google');
insert into vendor_staff (vendor_id, user_id) values
  ('6bbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '8fb00000-0000-4000-8000-000000000001');

-- catalog rows on the draft vendor (6bbbb...) and the active vendor (6aaaa...)
insert into categories (id, vendor_id, name) values
  ('8fb00000-0000-4000-8000-000000000010', '6bbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '{"en": "DC"}'),
  ('8fb00000-0000-4000-8000-000000000011', '6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '{"en": "AC"}');
insert into items (id, vendor_id, category_id, name, deleted_at) values
  ('8fb00000-0000-4000-8000-000000000012', '6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   '8fb00000-0000-4000-8000-000000000011', '{"en": "Gone"}', now());
insert into item_variants (id, item_id, label, price) values
  ('8fb00000-0000-4000-8000-000000000013', '6e000000-0000-0000-0000-000000000002', '{"en": "DV"}', 100),
  ('8fb00000-0000-4000-8000-000000000014', '8fb00000-0000-4000-8000-000000000012', '{"en": "XV"}', 100),
  ('8fb00000-0000-4000-8000-000000000015', '6e000000-0000-0000-0000-000000000001', '{"en": "AV"}', 100);
insert into weight_options (id, item_id, grams) values
  ('8fb00000-0000-4000-8000-000000000016', '6e000000-0000-0000-0000-000000000002', 500);
insert into option_groups (id, vendor_id, name, kind) values
  ('8fb00000-0000-4000-8000-000000000017', '6bbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '{"en": "DG"}', 'extra');
insert into item_option_groups (item_id, group_id) values
  ('6e000000-0000-0000-0000-000000000002', '8fb00000-0000-4000-8000-000000000017');
insert into options (id, group_id, name) values
  ('8fb00000-0000-4000-8000-000000000018', '8fb00000-0000-4000-8000-000000000017', '{"en": "DO"}');
insert into option_variant_prices (option_id, variant_id, price) values
  ('8fb00000-0000-4000-8000-000000000018', '8fb00000-0000-4000-8000-000000000013', 50);

-- a plain customer sees none of the draft vendor's catalog, nor the
-- soft-deleted item and its variant
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"61111111-1111-1111-1111-111111111111"}', false);
select t_assert((select count(*) from items where id in (
   '6e000000-0000-0000-0000-000000000001',
   '6e000000-0000-0000-0000-000000000002',
   '8fb00000-0000-4000-8000-000000000012')) = 1,
  'customer sees only the live item of the active vendor');
select t_assert((select count(*) from categories
   where vendor_id = '6bbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb') = 0,
  'customer sees no draft-vendor categories');
select t_assert((select count(*) from item_variants where id in (
   '8fb00000-0000-4000-8000-000000000013',
   '8fb00000-0000-4000-8000-000000000014',
   '8fb00000-0000-4000-8000-000000000015')) = 1,
  'customer sees only the live variant');
select t_assert((select count(*) from weight_options) = 0,
  'customer sees no draft-vendor weight options');
select t_assert((select count(*) from option_groups) = 0,
  'customer sees no draft-vendor option groups');
select t_assert((select count(*) from item_option_groups) = 0,
  'customer sees no draft-vendor item option links');
select t_assert((select count(*) from options) = 0,
  'customer sees no draft-vendor options');
select t_assert((select count(*) from option_variant_prices) = 0,
  'customer sees no draft-vendor option prices');
reset role;

-- the draft vendor's own staff sees its full catalog
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"8fb00000-0000-4000-8000-000000000001"}', false);
select t_assert((select count(*) from items
   where vendor_id = '6bbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb') = 1,
  'vendor staff sees own draft catalog');
select t_assert((select count(*) from option_groups) = 1,
  'vendor staff sees own option groups');
reset role;

-- admin sees everything, including the soft-deleted row? no: deleted rows
-- stay hidden from reads; admin sees the draft catalog
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"64444444-4444-4444-4444-444444444444"}', false);
select t_assert((select count(*) from items
   where vendor_id = '6bbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb') = 1,
  'admin sees the draft catalog');
select t_assert((select count(*) from items where deleted_at is not null) = 0,
  'soft-deleted items stay hidden from reads');
reset role;
