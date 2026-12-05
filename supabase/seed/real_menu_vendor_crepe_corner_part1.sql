-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Vendor crepe corner.

begin;
insert into vendors (id, type_code, slug, name, description, status,
                     supports_pickup, supports_delivery, attributes)
values ('594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'restaurant', 'crepe-corner', '{"ar": "كريب كورنر", "en": "Crepe Corner"}', '{"ar": "كريب ورول حلو وحادق", "en": "Sweet and savoury crepes and rolls"}', 'active', true, true,
        '{"seed": "real-menu-test", "source": "crepecorner.csv"}')
on conflict (slug) do update
  set name = excluded.name, description = excluded.description, status = 'active',
      supports_pickup = true, supports_delivery = true, attributes = excluded.attributes;

insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min, location, is_active)
values ('b2270cc2-9e93-54ac-8495-9fc30dde0479', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'Maadi', 'Maadi, Cairo (seed location, not a verified storefront)', array['+20224567890'], 20,
        ST_GeogFromText('SRID=4326;POINT(29.96 31.26)'), true)
on conflict (id) do update
  set name = excluded.name, address = excluded.address, prep_time_min = excluded.prep_time_min,
      location = excluded.location, is_active = true;

delete from branch_hours where branch_id = 'b2270cc2-9e93-54ac-8495-9fc30dde0479';
insert into branch_hours (branch_id, weekday, opens, closes)
select 'b2270cc2-9e93-54ac-8495-9fc30dde0479', w, time '00:00', time '00:00' from generate_series(0, 6) w;

insert into categories (id, vendor_id, name, sort_order) values ('60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '{"ar": "كريب ورول", "en": "Crepes and rolls"}', 1)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('b5deaa52-4cd8-59ff-80d8-949995810c1a', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '{"ar": "لحوم", "en": "Meats"}', 2)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('daf61b2a-c3bd-5c61-8dd8-267cb488aad0', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '{"ar": "جبن", "en": "Cheese"}', 3)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('4a2faf7b-8f07-51d3-8d72-d6a93bc4997b', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '{"ar": "سمك", "en": "Fish"}', 4)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('f0574481-c9c7-5595-8c89-d7550aa9449a', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '{"ar": "حلو", "en": "Sweet"}', 5)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('0f8d9802-b99c-5000-a061-23605c7b2bfe', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '{"ar": "بطاطس", "en": "Fries"}', 6)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('4de97a43-857f-5dc9-80e9-5668be01a291', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "بانيه", "en": "Pane crepe"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d9cd0c87-34a3-5f84-bd73-8bd43892bce4', '4de97a43-857f-5dc9-80e9-5668be01a291', '{}', 7000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('c45b4acd-c57d-50c8-8740-36dee85ab1e1', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "بانيه حار", "en": "Spicy pane crepe"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('b0399a11-8abb-58ee-bfc7-0e53557abbba', 'c45b4acd-c57d-50c8-8740-36dee85ab1e1', '{}', 7000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('63ca1029-8f04-55a4-bbbf-96c216022f75', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "كريسبي", "en": "Crispy crepe"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d67bbf69-4c77-5751-b2ab-aeb31e770800', '63ca1029-8f04-55a4-bbbf-96c216022f75', '{}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('3f058b97-e60a-536d-a17b-09fc2ddc4d10', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "سوبر كرانشي", "en": "Super crunchy crepe"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('7e9e2696-8b07-5499-9c83-46f8fdd925e6', '3f058b97-e60a-536d-a17b-09fc2ddc4d10', '{}', 9500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('5b419d4b-6a98-547e-89cc-f9e646c87a19', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "ستريبس حار", "en": "Spicy strips crepe"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('343af02c-f24a-50b2-9449-46c0ee9e0081', '5b419d4b-6a98-547e-89cc-f9e646c87a19', '{}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('0cc3a11d-cde5-5b11-bec9-abd80a51b65d', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "زينجر", "en": "Zinger crepe"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ef4d152a-88c7-5462-9cbe-4353a7121483', '0cc3a11d-cde5-5b11-bec9-abd80a51b65d', '{}', 10500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('3b40b99b-b539-5c51-9593-6bc3b334070d', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "شيش طاووق", "en": "Shish tawook crepe"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('44c395c3-53d2-5dfd-905c-ddbbbbd66e66', '3b40b99b-b539-5c51-9593-6bc3b334070d', '{}', 12000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('5f197f69-b37a-53bb-ac37-15c5cb483b28', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "شاورما فراخ", "en": "Chicken shawarma crepe"}', 8, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f4476748-027d-509c-85da-bafd6d9f6026', '5f197f69-b37a-53bb-ac37-15c5cb483b28', '{}', 12000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6148c5a0-792d-58d6-9723-b13fe57d2984', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "ميكس فراخ", "en": "Mixed chicken crepe"}', 9, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d1975032-a332-5ed9-a466-80129af97337', '6148c5a0-792d-58d6-9723-b13fe57d2984', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('e38cdcb5-db67-5635-ba16-a285210201db', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "فاهيتا فراخ", "en": "Chicken fajita crepe"}', 10, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0c2878e2-7323-5625-9b07-d84045b29ffc', 'e38cdcb5-db67-5635-ba16-a285210201db', '{}', 12000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('db1f651e-bcf6-5726-a606-ac483a6c44ae', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "كوردن بلو", "en": "Cordon bleu crepe"}', 11, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('96a2881a-f0a7-5131-bc90-9b530b7b6fd1', 'db1f651e-bcf6-5726-a606-ac483a6c44ae', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('8f1e8e3d-8fb1-55c4-8862-c864be59fd2d', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "رانش", "en": "Ranch crepe"}', 12, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('5e96d301-b1b1-53cb-9b02-a36ec0746fd5', '8f1e8e3d-8fb1-55c4-8862-c864be59fd2d', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('4d718cd8-2e96-53de-b648-1582f16132d5', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "بافلو", "en": "Buffalo crepe"}', 13, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('26a0a4a0-0812-5d5d-8b12-acb408262202', '4d718cd8-2e96-53de-b648-1582f16132d5', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('e151dff3-208f-5db5-85c6-8bc94966e4f9', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "سمايل", "en": "Smile crepe"}', 14, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('a2ef52b9-6d8a-5e14-9eaf-3e2d9ddb9959', 'e151dff3-208f-5db5-85c6-8bc94966e4f9', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('341892c5-7ec3-5a8e-9c1b-c9ca98526a30', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "على هواك", "en": "Build-your-own crepe"}', 15, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('278730bc-9445-54c7-b70e-3bb57e71a58a', '341892c5-7ec3-5a8e-9c1b-c9ca98526a30', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('97872ccc-d654-5fba-9ddd-d90ffec8d917', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "كورنر", "en": "Corner special crepe"}', 16, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('9c3bf45d-2038-5cf5-84ba-da55ed39d563', '97872ccc-d654-5fba-9ddd-d90ffec8d917', '{}', 17000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('676b1869-ac71-5312-a4b6-548178ca4523', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '60590d6e-d8b4-5dff-a0ff-21ed13ea64be', '{"ar": "بطاطس", "en": "Fries crepe"}', 17, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ab1f3a49-feb5-5673-8389-b9889db5472b', '676b1869-ac71-5312-a4b6-548178ca4523', '{}', 6500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('99a3c192-3974-5494-8988-06091dd00fba', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'b5deaa52-4cd8-59ff-80d8-949995810c1a', '{"ar": "سوسيس", "en": "Sausage"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('dc2f681f-1967-5568-ab7c-992657b52a26', '99a3c192-3974-5494-8988-06091dd00fba', '{}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6dc8bfe8-53fa-5b86-ba4d-6ff3d223fccf', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'b5deaa52-4cd8-59ff-80d8-949995810c1a', '{"ar": "هوت دوج", "en": "Hot dog"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d7c78bcc-be75-53e5-81bd-26cad0e86084', '6dc8bfe8-53fa-5b86-ba4d-6ff3d223fccf', '{}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('635ad2e2-cf1c-5b6b-989f-a8401d379508', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'b5deaa52-4cd8-59ff-80d8-949995810c1a', '{"ar": "برجر", "en": "Burger"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ecb6db56-2ab7-507d-b238-bdf5a44047d4', '635ad2e2-cf1c-5b6b-989f-a8401d379508', '{}', 11000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('1567393b-d1b7-515d-a171-add53c855619', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'b5deaa52-4cd8-59ff-80d8-949995810c1a', '{"ar": "سجق", "en": "Sogok"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('8bc00a44-2e02-5af1-9976-2e3dbae9a9e9', '1567393b-d1b7-515d-a171-add53c855619', '{}', 11000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('3a70e4e5-45d5-5a48-bc51-b5a48a1f8fb9', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'b5deaa52-4cd8-59ff-80d8-949995810c1a', '{"ar": "ميكس لحوم", "en": "Mixed meats"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('7c445a02-df7c-5d9e-bb38-d17938c75c66', '3a70e4e5-45d5-5a48-bc51-b5a48a1f8fb9', '{}', 14000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('b66d92ac-eac8-5f9e-a6ef-a72839c9281c', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'b5deaa52-4cd8-59ff-80d8-949995810c1a', '{"ar": "تشيز برجر", "en": "Cheeseburger"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('af7ea08c-b5d5-5204-9741-9f69b920523b', 'b66d92ac-eac8-5f9e-a6ef-a72839c9281c', '{}', 12500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('dc79e182-37bc-5b88-90c4-43c711655f57', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'b5deaa52-4cd8-59ff-80d8-949995810c1a', '{"ar": "برجر فريش", "en": "Fresh burger"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('6ea8206c-e54a-59ca-812f-f0ef53b5c134', 'dc79e182-37bc-5b88-90c4-43c711655f57', '{}', 15000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('c272e14a-9716-5766-803f-436407d17857', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'daf61b2a-c3bd-5c61-8dd8-267cb488aad0', '{"ar": "موزاريلا شرقي", "en": "Sharp mozzarella"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('52f906ce-4673-5e35-a675-351f9c295a30', 'c272e14a-9716-5766-803f-436407d17857', '{}', 5000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('717378a2-dabb-51f2-8b31-dd70a14e9496', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'daf61b2a-c3bd-5c61-8dd8-267cb488aad0', '{"ar": "شيدر", "en": "Cheddar"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('1c31d739-bdea-5722-8952-4a57df2d8d26', '717378a2-dabb-51f2-8b31-dd70a14e9496', '{}', 6000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('21df348e-44d0-5f3b-9e70-de96912c458f', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'daf61b2a-c3bd-5c61-8dd8-267cb488aad0', '{"ar": "رومي", "en": "Roumi cheese"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('2427af3f-8e11-54bd-844c-9176084a4d7a', '21df348e-44d0-5f3b-9e70-de96912c458f', '{}', 6000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('92a20612-46f7-5454-88c7-05204387d30b', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'daf61b2a-c3bd-5c61-8dd8-267cb488aad0', '{"ar": "ميكس جبن", "en": "Mixed cheese"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f55bb7ae-b1e9-58be-b0e2-d75900334305', '92a20612-46f7-5454-88c7-05204387d30b', '{}', 7000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('10fe6dd5-378e-57c5-9f90-9f9f3cb6373b', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '4a2faf7b-8f07-51d3-8d72-d6a93bc4997b', '{"ar": "تونه", "en": "Tuna"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('dd6e9cab-3f32-5ea3-9592-adffc122a9b0', '10fe6dd5-378e-57c5-9f90-9f9f3cb6373b', '{}', 12000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

commit;
