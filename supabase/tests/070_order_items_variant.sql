-- 0076: an order line remembers its variant: found from the item and the label
-- at insert, left empty when nothing matches. Rolls back.
reset role;
begin;

insert into auth.users (id) values ('ab000000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('ab000000-0000-4000-8000-000000000001', 'google', true);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('ab000000-0000-4000-8000-0000000000b1', 'restaurant', 'ovar-co',
   '{"ar": "أ", "en": "A"}', 'active', 'platform_riders');
insert into items (id, vendor_id, name) values
  ('ab000000-0000-4000-8000-0000000000c1', 'ab000000-0000-4000-8000-0000000000b1', '{"en": "Pizza"}');
insert into item_variants (id, item_id, label, price, sort_order) values
  ('ab000000-0000-4000-8000-0000000000d1', 'ab000000-0000-4000-8000-0000000000c1', '{"en": "Small"}', 5000, 1),
  ('ab000000-0000-4000-8000-0000000000d2', 'ab000000-0000-4000-8000-0000000000c1', '{"en": "Large"}', 9000, 2);
insert into orders (id, customer_id) values
  ('ab000000-0000-4000-8000-0000000000e1', 'ab000000-0000-4000-8000-000000000001');
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('ab000000-0000-4000-8000-0000000000f1', 'ab000000-0000-4000-8000-0000000000e1',
   'ab000000-0000-4000-8000-0000000000b1', 'delivery_platform');
insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total) values
  ('ab000000-0000-4000-8000-000000000a01', 'ab000000-0000-4000-8000-0000000000f1',
   'ab000000-0000-4000-8000-0000000000c1', '{"en": "Pizza"}', '{"en": "Large"}', 1, 9000, 9000),
  ('ab000000-0000-4000-8000-000000000a02', 'ab000000-0000-4000-8000-0000000000f1',
   'ab000000-0000-4000-8000-0000000000c1', '{"en": "Pizza"}', '{"en": "Gone"}', 1, 1000, 1000);

select t_assert((select variant_id from order_items where id = 'ab000000-0000-4000-8000-000000000a01')
  = 'ab000000-0000-4000-8000-0000000000d2', 'a new line finds its variant from the label');
select t_assert((select variant_id is null from order_items where id = 'ab000000-0000-4000-8000-000000000a02'),
  'a label that no variant has leaves the variant empty');

-- an explicit variant is never overwritten
insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total, variant_id) values
  ('ab000000-0000-4000-8000-000000000a03', 'ab000000-0000-4000-8000-0000000000f1',
   'ab000000-0000-4000-8000-0000000000c1', '{"en": "Pizza"}', '{"en": "Large"}', 1, 9000, 9000,
   'ab000000-0000-4000-8000-0000000000d1');
select t_assert((select variant_id from order_items where id = 'ab000000-0000-4000-8000-000000000a03')
  = 'ab000000-0000-4000-8000-0000000000d1', 'a variant that is given is kept');

-- deleting a variant does not delete the order line
delete from item_variants where id = 'ab000000-0000-4000-8000-0000000000d2';
select t_assert((select variant_id is null from order_items where id = 'ab000000-0000-4000-8000-000000000a01'),
  'the line stays and its variant goes empty when the variant is removed');

rollback;
