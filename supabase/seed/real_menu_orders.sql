begin;

-- the login that owns the seeded orders: its auth.users row comes from the
-- admin API in tools/seed_real_menu_test.sh; the public row is written here
-- because the auth trigger only copies google and apple logins (the same
-- stand-in the SQL tests and tools/seed_cycle_test.sh use).
insert into users (id, auth_provider, display_name, phone, profile_complete, email)
select :'cust', 'google', 'Test Customer', '01000000000', true, 'seed-customer@marketak.test'
 where not exists (select 1 from users where id = :'cust');

insert into orders (id, customer_id, address_line, address_phone, address_location,
                    payment_method, items_total, delivery_fee_total, total_payable, placed_at)
select '3bda23f7-39ec-5f7e-befe-dca28c86ad25', :'cust', '23 Sharia July, Hada''iq El Qobbah, Cairo', '01000000001', ST_GeogFromText('SRID=4326;POINT(31.2831000 30.0789000)'),
       'cash', 24000, 2500, 26500, now() - interval '4 minutes'
 where not exists (select 1 from orders where id = '3bda23f7-39ec-5f7e-befe-dca28c86ad25');

insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, delivery_mode, flow_code,
                         status_code, items_total, delivery_fee_step, commission_pct,
                         commission_amount, vendor_payable, prep_time_min, created_at)
select 'f177b9d3-34da-5568-b8e5-f44d7d2c4751', '3bda23f7-39ec-5f7e-befe-dca28c86ad25', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c2ae3681-b302-5178-a445-881d30c41436', 'delivery', 'platform_riders', 'delivery_platform',
       'placed', 24000, 2500, 15, 3600, 20400, 20, now() - interval '4 minutes'
 where not exists (select 1 from order_parts where id = 'f177b9d3-34da-5568-b8e5-f44d7d2c4751');


insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total)
select '44c48e4c-a56a-5e39-8914-16581a38375b', 'f177b9d3-34da-5568-b8e5-f44d7d2c4751', '495b0f15-4b52-56df-acbc-f1cbb91a2204', '{"ar": "شاورما فراخ", "en": "Chicken shawarma"}', '{"ar": "كبير", "en": "Large"}', 2, 9000, 18000
 where not exists (select 1 from order_items where id = '44c48e4c-a56a-5e39-8914-16581a38375b');


insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total)
select '9d2cfb79-1bd6-547e-98d2-2911e131cdc5', 'f177b9d3-34da-5568-b8e5-f44d7d2c4751', 'fc8b78f3-4f2a-566b-8b88-e561c48a6882', '{"ar": "بطاطس شيد", "en": "Cheddar fries"}', null, 1, 6000, 6000
 where not exists (select 1 from order_items where id = '9d2cfb79-1bd6-547e-98d2-2911e131cdc5');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '3bda23f7-39ec-5f7e-befe-dca28c86ad25', 'f177b9d3-34da-5568-b8e5-f44d7d2c4751', 'placed', 'system', now() - interval '4 minutes'
 where not exists (select 1 from order_events where part_id = 'f177b9d3-34da-5568-b8e5-f44d7d2c4751' and status_code = 'placed');


insert into orders (id, customer_id, address_line, address_phone, address_location,
insert into orders (id, customer_id, address_line, address_phone, address_location,
                    payment_method, items_total, delivery_fee_total, total_payable, placed_at)
select '1be23aaa-d90c-5320-8768-517b2d374c30', :'cust', '12 Sharia El-Duwaidar, Hada''iq El Qobbah, Cairo', '01000000002', ST_GeogFromText('SRID=4326;POINT(31.2831000 30.0789000)'),
       'cash', 13500, 2500, 16000, now() - interval '18 minutes'
 where not exists (select 1 from orders where id = '1be23aaa-d90c-5320-8768-517b2d374c30');

insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, delivery_mode, flow_code,
                         status_code, items_total, delivery_fee_step, commission_pct,
                         commission_amount, vendor_payable, prep_time_min, created_at)
select 'f12912ff-d2d2-517a-9077-7e949e3590f2', '1be23aaa-d90c-5320-8768-517b2d374c30', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c2ae3681-b302-5178-a445-881d30c41436', 'delivery', 'platform_riders', 'delivery_platform',
       'placed', 13500, 2500, 15, 2025, 11475, 20, now() - interval '18 minutes'
 where not exists (select 1 from order_parts where id = 'f12912ff-d2d2-517a-9077-7e949e3590f2');


insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total)
select '3c786cd3-985f-50f4-bed0-80cb8a7c4aab', 'f12912ff-d2d2-517a-9077-7e949e3590f2', 'c5441778-2ec1-5947-8930-69a8f4b40945', '{"ar": "فتة شاورما", "en": "Shawarma fattah"}', '{"ar": "وسط", "en": "Medium"}', 1, 12500, 12500
 where not exists (select 1 from order_items where id = '3c786cd3-985f-50f4-bed0-80cb8a7c4aab');


insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total)
select '47ebbbf5-ab13-5783-9c0f-0af132066ed4', 'f12912ff-d2d2-517a-9077-7e949e3590f2', '6b8f41a0-c904-533b-92e9-c99979d5e0d5', '{"ar": "تومية", "en": "Garlic dip (toum)"}', null, 1, 1000, 1000
 where not exists (select 1 from order_items where id = '47ebbbf5-ab13-5783-9c0f-0af132066ed4');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '1be23aaa-d90c-5320-8768-517b2d374c30', 'f12912ff-d2d2-517a-9077-7e949e3590f2', 'placed', 'system', now() - interval '18 minutes'
 where not exists (select 1 from order_events where part_id = 'f12912ff-d2d2-517a-9077-7e949e3590f2' and status_code = 'placed');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '1be23aaa-d90c-5320-8768-517b2d374c30', 'f12912ff-d2d2-517a-9077-7e949e3590f2', 'accepted', 'vendor_staff', now() - interval '16 minutes'
 where not exists (select 1 from order_events where part_id = 'f12912ff-d2d2-517a-9077-7e949e3590f2' and status_code = 'accepted');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '1be23aaa-d90c-5320-8768-517b2d374c30', 'f12912ff-d2d2-517a-9077-7e949e3590f2', 'preparing', 'vendor_staff', now() - interval '12 minutes'
 where not exists (select 1 from order_events where part_id = 'f12912ff-d2d2-517a-9077-7e949e3590f2' and status_code = 'preparing');


insert into orders (id, customer_id, address_line, address_phone, address_location,
insert into orders (id, customer_id, address_line, address_phone, address_location,
                    payment_method, items_total, delivery_fee_total, total_payable, placed_at)
select 'a9de292e-6d0a-5309-a84d-3ec361d5f920', :'cust', '5 Sharia El-Gaish, Hada''iq El Qobbah, Cairo', '01000000003', ST_GeogFromText('SRID=4326;POINT(31.2831000 30.0789000)'),
       'cash', 16500, 2500, 19000, now() - interval '35 minutes'
 where not exists (select 1 from orders where id = 'a9de292e-6d0a-5309-a84d-3ec361d5f920');

insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, delivery_mode, flow_code,
                         status_code, items_total, delivery_fee_step, commission_pct,
                         commission_amount, vendor_payable, prep_time_min, created_at)
select 'f663afa6-b7a0-5eee-ada3-7d64fb0605af', 'a9de292e-6d0a-5309-a84d-3ec361d5f920', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c2ae3681-b302-5178-a445-881d30c41436', 'delivery', 'platform_riders', 'delivery_platform',
       'placed', 16500, 2500, 15, 2475, 14025, 20, now() - interval '35 minutes'
 where not exists (select 1 from order_parts where id = 'f663afa6-b7a0-5eee-ada3-7d64fb0605af');


insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total)
select '5e9b59a4-f214-58e8-8ade-e857c030b775', 'f663afa6-b7a0-5eee-ada3-7d64fb0605af', '85f13b2e-0e82-5e55-bb12-44e42bfd50f7', '{"ar": "بوكس شاورما ركنه", "en": "Rokna shawarma box"}', null, 1, 15500, 15500
 where not exists (select 1 from order_items where id = '5e9b59a4-f214-58e8-8ade-e857c030b775');


insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total)
select '7a24e74e-0e71-5f68-a028-06250e23849a', 'f663afa6-b7a0-5eee-ada3-7d64fb0605af', '38f2e5fc-15c3-5d2d-be27-d96f86a54b42', '{"ar": "مخلل مشكل", "en": "Mixed pickles"}', null, 2, 500, 1000
 where not exists (select 1 from order_items where id = '7a24e74e-0e71-5f68-a028-06250e23849a');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select 'a9de292e-6d0a-5309-a84d-3ec361d5f920', 'f663afa6-b7a0-5eee-ada3-7d64fb0605af', 'placed', 'system', now() - interval '35 minutes'
 where not exists (select 1 from order_events where part_id = 'f663afa6-b7a0-5eee-ada3-7d64fb0605af' and status_code = 'placed');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select 'a9de292e-6d0a-5309-a84d-3ec361d5f920', 'f663afa6-b7a0-5eee-ada3-7d64fb0605af', 'accepted', 'vendor_staff', now() - interval '33 minutes'
 where not exists (select 1 from order_events where part_id = 'f663afa6-b7a0-5eee-ada3-7d64fb0605af' and status_code = 'accepted');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select 'a9de292e-6d0a-5309-a84d-3ec361d5f920', 'f663afa6-b7a0-5eee-ada3-7d64fb0605af', 'preparing', 'vendor_staff', now() - interval '30 minutes'
 where not exists (select 1 from order_events where part_id = 'f663afa6-b7a0-5eee-ada3-7d64fb0605af' and status_code = 'preparing');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select 'a9de292e-6d0a-5309-a84d-3ec361d5f920', 'f663afa6-b7a0-5eee-ada3-7d64fb0605af', 'ready', 'vendor_staff', now() - interval '8 minutes'
 where not exists (select 1 from order_events where part_id = 'f663afa6-b7a0-5eee-ada3-7d64fb0605af' and status_code = 'ready');


insert into orders (id, customer_id, address_line, address_phone, address_location,
insert into orders (id, customer_id, address_line, address_phone, address_location,
                    payment_method, items_total, delivery_fee_total, total_payable, placed_at)
select '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f', :'cust', '9 Sharia Port Said, Hada''iq El Qobbah, Cairo', '01000000004', ST_GeogFromText('SRID=4326;POINT(31.2831000 30.0789000)'),
       'cash', 15500, 2500, 18000, now() - interval '1 day 3 hours'
 where not exists (select 1 from orders where id = '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f');

insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, delivery_mode, flow_code,
                         status_code, items_total, delivery_fee_step, commission_pct,
                         commission_amount, vendor_payable, prep_time_min, created_at)
select '5877e090-2ccf-5e2e-836e-6267358cc92d', '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c2ae3681-b302-5178-a445-881d30c41436', 'delivery', 'platform_riders', 'delivery_platform',
       'placed', 15500, 2500, 15, 2325, 13175, 20, now() - interval '1 day 3 hours'
 where not exists (select 1 from order_parts where id = '5877e090-2ccf-5e2e-836e-6267358cc92d');


insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total)
select '08203bee-1827-5473-8f80-a8770ef29557', '5877e090-2ccf-5e2e-836e-6267358cc92d', '099cab2e-5728-5631-a4f2-06854d02ef54', '{"ar": "وجبة شيش عربي", "en": "Arabic shish meal"}', null, 1, 13000, 13000
 where not exists (select 1 from order_items where id = '08203bee-1827-5473-8f80-a8770ef29557');


insert into order_items (id, part_id, item_id, item_name, variant_label, quantity, unit_price, line_total)
select 'b6418cb4-b13b-572a-b2a7-93764dc49313', '5877e090-2ccf-5e2e-836e-6267358cc92d', 'f58dc45a-60ba-5194-ac6f-a055b83554ca', '{"ar": "كلوسلو", "en": "Coleslaw"}', null, 1, 2500, 2500
 where not exists (select 1 from order_items where id = 'b6418cb4-b13b-572a-b2a7-93764dc49313');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f', '5877e090-2ccf-5e2e-836e-6267358cc92d', 'placed', 'system', now() - interval '1 day 3 hours'
 where not exists (select 1 from order_events where part_id = '5877e090-2ccf-5e2e-836e-6267358cc92d' and status_code = 'placed');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f', '5877e090-2ccf-5e2e-836e-6267358cc92d', 'accepted', 'vendor_staff', now() - interval '1 day 3 hours' + interval '2 minutes'
 where not exists (select 1 from order_events where part_id = '5877e090-2ccf-5e2e-836e-6267358cc92d' and status_code = 'accepted');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f', '5877e090-2ccf-5e2e-836e-6267358cc92d', 'preparing', 'vendor_staff', now() - interval '1 day 3 hours' + interval '6 minutes'
 where not exists (select 1 from order_events where part_id = '5877e090-2ccf-5e2e-836e-6267358cc92d' and status_code = 'preparing');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f', '5877e090-2ccf-5e2e-836e-6267358cc92d', 'ready', 'vendor_staff', now() - interval '1 day 3 hours' + interval '18 minutes'
 where not exists (select 1 from order_events where part_id = '5877e090-2ccf-5e2e-836e-6267358cc92d' and status_code = 'ready');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f', '5877e090-2ccf-5e2e-836e-6267358cc92d', 'picked_up', 'rider', now() - interval '1 day 3 hours' + interval '26 minutes'
 where not exists (select 1 from order_events where part_id = '5877e090-2ccf-5e2e-836e-6267358cc92d' and status_code = 'picked_up');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f', '5877e090-2ccf-5e2e-836e-6267358cc92d', 'on_the_way', 'rider', now() - interval '1 day 3 hours' + interval '28 minutes'
 where not exists (select 1 from order_events where part_id = '5877e090-2ccf-5e2e-836e-6267358cc92d' and status_code = 'on_the_way');


insert into order_events (order_id, part_id, status_code, actor_role, at)
select '5e4b361c-07ae-51d3-b2aa-5b7e18275e8f', '5877e090-2ccf-5e2e-836e-6267358cc92d', 'delivered', 'rider', now() - interval '1 day 3 hours' + interval '44 minutes'
 where not exists (select 1 from order_events where part_id = '5877e090-2ccf-5e2e-836e-6267358cc92d' and status_code = 'delivered');

commit;
