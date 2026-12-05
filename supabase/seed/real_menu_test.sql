begin;
-- Seed the real Rokna Cafe menu into the TEST Supabase project.
-- Source: the printed menu Ali sent on 4 Dec 2026 (Telegram), transcribed to
-- web/tests/fixtures/menus/rokna.csv. Prices are the printed EGP prices, stored
-- as integer piasters. English names are a translation of the printed Arabic
-- (the menu is Arabic only). Ids are deterministic, so a re-run updates the
-- same rows instead of duplicating the menu.

insert into vendors (id, type_code, slug, name, description, status,
                     supports_pickup, supports_delivery, attributes)
values ('6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'restaurant', 'rokna-cafe', '{"ar": "ركنة كافيه", "en": "Rokna Cafe"}', '{"ar": "مطعم وكافيه ركنة: سندوتشات وفتات وبوكسات", "en": "Rokna Cafe: sandwiches, fattah and boxes"}',
        'active', true, true, '{"seed": "real-menu-test", "source": "rokna.csv"}')
on conflict (slug) do update
  set name = excluded.name, description = excluded.description, status = 'active',
      supports_pickup = excluded.supports_pickup,
      supports_delivery = excluded.supports_delivery,
      attributes = excluded.attributes;

insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min, location, is_active)
values ('c2ae3681-b302-5178-a445-881d30c41436', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'Hada''iq El Qobbah',
        '87 Sharia El-Duwaidar, King Park Mall, Hada''iq El Qobbah, Cairo',
        array['+20224567890'], 20,
        ST_GeogFromText('SRID=4326;POINT(31.2823102 30.0794073)'), true)
on conflict (id) do update
  set address = excluded.address, phones = excluded.phones,
      prep_time_min = excluded.prep_time_min, location = excluded.location, is_active = true;

delete from branch_hours where branch_id = 'c2ae3681-b302-5178-a445-881d30c41436';
insert into branch_hours (branch_id, weekday, opens, closes)
select 'c2ae3681-b302-5178-a445-881d30c41436', w, time '00:00', time '00:00' from generate_series(0, 6) w;

insert into categories (id, vendor_id, name, sort_order) values ('3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '{"ar": "المقبلات", "en": "Starters"}', 1)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('86d81d5e-5ee6-57bf-97d3-a24cd02498dd', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '{"ar": "الفتات العائلى", "en": "Family fattah"}', 2)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('f745aaf7-92d3-5bc2-9624-a8ad576abf3b', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '{"ar": "البوكسات", "en": "Boxes"}', 3)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('a231368f-ba20-5a82-8bb5-cf5d4d4b20c7', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '{"ar": "الفتات", "en": "Fattah"}', 4)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '{"ar": "السندوتش السوري", "en": "Syrian sandwiches"}', 5)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('0fc9735d-127e-5597-bde2-ef92ed4ddc05', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '{"ar": "السندوتش الكيزر", "en": "Kaiser sandwiches"}', 6)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('839b5bec-ab8d-5fa8-b807-0ed56a8df632', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '{"ar": "السندوتش الفرنساوي", "en": "French sandwiches"}', 7)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('7e3678f3-abc6-55b4-8f51-4a915c01b105', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '{"ar": "الوجبات العربي", "en": "Arabic meals"}', 8)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('1c386be0-2807-5557-8fc8-d8d9d14c7f13', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "باكيت بطاطس", "en": "Packet of fries"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ae21e0de-d310-511c-a85e-105d35cf0873', '1c386be0-2807-5557-8fc8-d8d9d14c7f13', '{}', 2500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('fc8b78f3-4f2a-566b-8b88-e561c48a6882', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "بطاطس شيد", "en": "Cheddar fries"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('eab086da-b7ed-57af-b318-3317180e55d3', 'fc8b78f3-4f2a-566b-8b88-e561c48a6882', '{}', 6000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('764c034e-0084-5990-b8fa-287f74b37b9e', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "بطاطس شيدر هالبينو", "en": "Cheddar jalapeno fries"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('a788c493-644a-5d59-85bb-19e2fcdc9f28', '764c034e-0084-5990-b8fa-287f74b37b9e', '{}', 6000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('153d6185-7155-5bbe-9056-afa82e3300df', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "بطاطس ميكس صوصات", "en": "Fries with mixed sauces"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('2ce1fd66-394d-5d98-987a-18ee01f39a48', '153d6185-7155-5bbe-9056-afa82e3300df', '{}', 6000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('b054ae71-5290-56cf-87e0-5bde8a68e4f6', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "بطاطس شيدر + استربس أو زنجر أو كرسبي", "en": "Cheddar fries with strips, zinger or crispy"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f25eced8-207f-540a-a60a-dce7b60e35a2', 'b054ae71-5290-56cf-87e0-5bde8a68e4f6', '{}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6b8f41a0-c904-533b-92e9-c99979d5e0d5', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "تومية", "en": "Garlic dip (toum)"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('89a49704-796c-54e9-99bb-6ae3b869c624', '6b8f41a0-c904-533b-92e9-c99979d5e0d5', '{}', 1000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('fb7e5e70-157c-5ba4-8852-444699c6112d', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "تومية اكسترا", "en": "Garlic dip, extra"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('e5da2b3f-727d-58db-bc66-da554e0bc36d', 'fb7e5e70-157c-5ba4-8852-444699c6112d', '{}', 2500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('705ed0cf-ea69-5dee-8f9a-4f544976aa13', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "تومية سبايسي", "en": "Spicy garlic dip"}', 8, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('39c95ac4-2916-5b44-b01f-38b8ec449810', '705ed0cf-ea69-5dee-8f9a-4f544976aa13', '{}', 1000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('a6af2516-2da6-5bff-ade2-0dc4f06c6882', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "تومية سبايسي اكسترا", "en": "Spicy garlic dip, extra"}', 9, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('4c857106-3547-5bec-8fa9-358aee974a9f', 'a6af2516-2da6-5bff-ade2-0dc4f06c6882', '{}', 2500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('38f2e5fc-15c3-5d2d-be27-d96f86a54b42', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "مخلل مشكل", "en": "Mixed pickles"}', 10, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('609cfff8-deb3-59d1-9d02-a736576ccca5', '38f2e5fc-15c3-5d2d-be27-d96f86a54b42', '{}', 500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('e322ee86-3841-5eb9-9e7d-218593a1fe57', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "مخلل مشكل اكسترا", "en": "Mixed pickles, extra"}', 11, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('cc3cdbfc-c50f-5794-a924-beca97ef1b8f', 'e322ee86-3841-5eb9-9e7d-218593a1fe57', '{}', 1000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('f58dc45a-60ba-5194-ac6f-a055b83554ca', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '3d3e5577-8c89-58dd-bbb2-ed8c07551c56', '{"ar": "كلوسلو", "en": "Coleslaw"}', 12, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('845b58d2-83af-58bb-8cd6-9da3bffb8ad0', 'f58dc45a-60ba-5194-ac6f-a055b83554ca', '{}', 2500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('076be2c6-0c33-53e4-b152-6e643e0f457b', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '86d81d5e-5ee6-57bf-97d3-a24cd02498dd', '{"ar": "صنية فتة عائلية", "en": "Family fattah tray"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('fd0bda7f-26d6-5b89-a7b4-05c33f9acbb1', '076be2c6-0c33-53e4-b152-6e643e0f457b', '{}', 50000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('a126c628-8540-5b77-9955-dd61ca1e573f', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '86d81d5e-5ee6-57bf-97d3-a24cd02498dd', '{"ar": "صنية ميكس ركنة", "en": "Rokna mix tray"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('6f540c89-e822-5926-910b-02f478394f01', 'a126c628-8540-5b77-9955-dd61ca1e573f', '{}', 60000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('85f13b2e-0e82-5e55-bb12-44e42bfd50f7', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'f745aaf7-92d3-5bc2-9624-a8ad576abf3b', '{"ar": "بوكس شاورما ركنه", "en": "Rokna shawarma box"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('04124c35-476d-5c83-9813-3b8df7531416', '85f13b2e-0e82-5e55-bb12-44e42bfd50f7', '{}', 15500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('c2936144-f936-55b7-8a22-13658b5e345a', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'f745aaf7-92d3-5bc2-9624-a8ad576abf3b', '{"ar": "بوكس ركنة عائلي", "en": "Rokna family box"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('16140c5f-72b2-53dc-a304-d91c14d072d9', 'c2936144-f936-55b7-8a22-13658b5e345a', '{}', 32000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('bb6ed2c4-0236-5e60-af53-2169cfb5bca5', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'f745aaf7-92d3-5bc2-9624-a8ad576abf3b', '{"ar": "بوكس ميكس ركنة", "en": "Rokna mix box"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('8ddf7994-dc5b-5d9a-a8e5-937f6cfda2ee', 'bb6ed2c4-0236-5e60-af53-2169cfb5bca5', '{}', 35000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('07e039ef-aa26-505a-bd5c-af00b2fd8566', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'f745aaf7-92d3-5bc2-9624-a8ad576abf3b', '{"ar": "بوكس كايزر جامبو", "en": "Kaiser jumbo box"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('5da700d6-6416-58ec-9426-e16a2a0e1305', '07e039ef-aa26-505a-bd5c-af00b2fd8566', '{}', 30000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('04b4540b-f49d-5bde-9ae8-d89383185075', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'f745aaf7-92d3-5bc2-9624-a8ad576abf3b', '{"ar": "بوكس فرنساوي", "en": "French bread box"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('695b002f-6406-5035-b3bf-94c9d25caf13', '04b4540b-f49d-5bde-9ae8-d89383185075', '{}', 35000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('c5441778-2ec1-5947-8930-69a8f4b40945', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'a231368f-ba20-5a82-8bb5-cf5d4d4b20c7', '{"ar": "فتة شاورما", "en": "Shawarma fattah"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('de215eb5-fb42-5154-8bb7-708082e8387a', 'c5441778-2ec1-5947-8930-69a8f4b40945', '{"ar": "وسط", "en": "Medium"}', 12500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('4d2be60d-1daf-58b8-8ef7-271aebef2734', 'c5441778-2ec1-5947-8930-69a8f4b40945', '{"ar": "كبير", "en": "Large"}', 15000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('43a248d6-48f4-53d8-a644-8fa8b3df38e9', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'a231368f-ba20-5a82-8bb5-cf5d4d4b20c7', '{"ar": "فتة شاورما + موتزريلا", "en": "Shawarma fattah with mozzarella"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('92d4ad5a-c2df-562a-b84a-13ab6843f391', '43a248d6-48f4-53d8-a644-8fa8b3df38e9', '{"ar": "وسط", "en": "Medium"}', 14500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('934893dd-86d4-599b-94fe-de7e7b96ae5b', '43a248d6-48f4-53d8-a644-8fa8b3df38e9', '{"ar": "كبير", "en": "Large"}', 17000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ab95cf0d-9b77-5505-85ad-ae186ad56573', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'a231368f-ba20-5a82-8bb5-cf5d4d4b20c7', '{"ar": "فتة شيش طاووق", "en": "Shish tawook fattah"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('24265c72-43b8-54d2-b263-9e21bac56e32', 'ab95cf0d-9b77-5505-85ad-ae186ad56573', '{"ar": "وسط", "en": "Medium"}', 15000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('196a3832-6210-5621-a090-b2e18d7e7627', 'ab95cf0d-9b77-5505-85ad-ae186ad56573', '{"ar": "كبير", "en": "Large"}', 18000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('a3f2a1e9-c678-552b-8a89-46dd627f3b6b', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'a231368f-ba20-5a82-8bb5-cf5d4d4b20c7', '{"ar": "فتة زنجر", "en": "Zinger fattah"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('a06018b5-127f-56fa-95e8-99d51a44031d', 'a3f2a1e9-c678-552b-8a89-46dd627f3b6b', '{"ar": "وسط", "en": "Medium"}', 14000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ab7ab6e1-5b35-5572-868f-a4b846d3542a', 'a3f2a1e9-c678-552b-8a89-46dd627f3b6b', '{"ar": "كبير", "en": "Large"}', 18000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('41290d56-5421-5bbb-a1ec-569450fd80c6', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'a231368f-ba20-5a82-8bb5-cf5d4d4b20c7', '{"ar": "فتة كرسبي", "en": "Crispy fattah"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d46b9238-0ac3-5860-a765-d1a45735d8d2', '41290d56-5421-5bbb-a1ec-569450fd80c6', '{"ar": "وسط", "en": "Medium"}', 14000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ee4bad0c-8aeb-5c37-9d66-126291d79910', '41290d56-5421-5bbb-a1ec-569450fd80c6', '{"ar": "كبير", "en": "Large"}', 18000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('02553dfb-da18-5d84-90a6-195019288735', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'a231368f-ba20-5a82-8bb5-cf5d4d4b20c7', '{"ar": "فتة بانيه", "en": "Pane fattah"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('25f82a0b-c944-59ec-9aae-6cfa6b22f902', '02553dfb-da18-5d84-90a6-195019288735', '{"ar": "وسط", "en": "Medium"}', 14000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('b5c31b3a-7d90-5c6f-90d6-c52ad1663714', '02553dfb-da18-5d84-90a6-195019288735', '{"ar": "كبير", "en": "Large"}', 18000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('e8c12696-f0c5-554e-9989-d4d4ff889e77', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'a231368f-ba20-5a82-8bb5-cf5d4d4b20c7', '{"ar": "فتة استربس", "en": "Strips fattah"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('04d379a4-a9ad-5f7a-8eaf-208732682874', 'e8c12696-f0c5-554e-9989-d4d4ff889e77', '{"ar": "وسط", "en": "Medium"}', 14000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0c34089c-3cb0-5b66-bcb6-6ec6dc325a8d', 'e8c12696-f0c5-554e-9989-d4d4ff889e77', '{"ar": "كبير", "en": "Large"}', 18000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('7e90c424-3c1f-5342-a2e2-f132eba7f0af', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'a231368f-ba20-5a82-8bb5-cf5d4d4b20c7', '{"ar": "فتة ميكس ركنة", "en": "Rokna mix fattah"}', 8, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('5dd91fe3-baa9-5792-9a9c-c058b4498660', '7e90c424-3c1f-5342-a2e2-f132eba7f0af', '{"ar": "كبير", "en": "Large"}', 19000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('495b0f15-4b52-56df-acbc-f1cbb91a2204', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "شاورما فراخ", "en": "Chicken shawarma"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0c2b8ca6-4e5e-56a6-80d0-78763167ec5f', '495b0f15-4b52-56df-acbc-f1cbb91a2204', '{"ar": "وسط", "en": "Medium"}', 7000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('080df081-3eee-595c-801d-f7bda37f02b5', '495b0f15-4b52-56df-acbc-f1cbb91a2204', '{"ar": "كبير", "en": "Large"}', 9000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('8557d390-5695-54c7-81b9-845d8f3b9bc9', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "شاورما فراخ صاروخ", "en": "Chicken shawarma, jumbo (Sarookh)"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('713306af-bc27-521c-9b8b-3772b15811b7', '8557d390-5695-54c7-81b9-845d8f3b9bc9', '{"ar": "كبير", "en": "Large"}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('d36a56c8-28c9-52b5-97ae-c52b12552c90', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "شاورما فراخ بطاطس", "en": "Chicken shawarma with fries"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('16cb5b36-637b-5164-8c96-a846c95d5853', 'd36a56c8-28c9-52b5-97ae-c52b12552c90', '{"ar": "وسط", "en": "Medium"}', 8000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d6994da0-2f42-56a4-af08-1a8256997ca1', 'd36a56c8-28c9-52b5-97ae-c52b12552c90', '{"ar": "كبير", "en": "Large"}', 10000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('8f377d1f-9849-5566-ba55-950e84307e16', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "شاورما موتزريلا", "en": "Shawarma with mozzarella"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('6e7b211b-b33e-59ef-b3ed-2016657f26c2', '8f377d1f-9849-5566-ba55-950e84307e16', '{"ar": "وسط", "en": "Medium"}', 8000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f7106d1f-4a21-59aa-b92a-4156ade4deae', '8f377d1f-9849-5566-ba55-950e84307e16', '{"ar": "كبير", "en": "Large"}', 10000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('4b4a2ac5-e75d-5f92-988a-9a3cc78b033c', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "شاورما بطاطس موتزريلا", "en": "Shawarma with fries and mozzarella"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('30638a4b-dc4d-547c-8bfd-a2364942ea1a', '4b4a2ac5-e75d-5f92-988a-9a3cc78b033c', '{"ar": "وسط", "en": "Medium"}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f0300d73-a9d1-5a8b-a97f-5a20d3013cab', '4b4a2ac5-e75d-5f92-988a-9a3cc78b033c', '{"ar": "كبير", "en": "Large"}', 11000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('1dda4ee9-c5af-54d2-aa27-55ede9292627', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "شيش طاووق", "en": "Shish tawook"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('2f840a78-6d8e-5f92-a7c0-a0680aaf4c19', '1dda4ee9-c5af-54d2-aa27-55ede9292627', '{"ar": "كبير", "en": "Large"}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6425dc6e-cc7d-52f9-a731-9ffc880deb22', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "شيش طاووق موتزريلا", "en": "Shish tawook with mozzarella"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('213670e7-8a40-553f-bf9c-ae30e4ae3ccc', '6425dc6e-cc7d-52f9-a731-9ffc880deb22', '{"ar": "كبير", "en": "Large"}', 11000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('47c66171-73eb-5e8f-836a-2608c7e10cb6', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "زنجر سوري", "en": "Zinger, Syrian bread"}', 8, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('327ed3a2-4d82-5c6b-8c12-a1b9a8e1d4ce', '47c66171-73eb-5e8f-836a-2608c7e10cb6', '{"ar": "كبير", "en": "Large"}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('d5b123f0-7a93-5a5d-bdca-be9560a648a3', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "زنجر سوري موتزريلا", "en": "Zinger with mozzarella, Syrian bread"}', 9, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('183ade6d-9052-5257-a3e5-a4f0382ee89a', 'd5b123f0-7a93-5a5d-bdca-be9560a648a3', '{"ar": "كبير", "en": "Large"}', 11000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('f61b48c4-5e04-5ad0-9af9-a17942617366', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "بانيه سوري", "en": "Pane, Syrian bread"}', 10, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f91b403b-f1c7-533c-a5d8-bcb66fbc0166', 'f61b48c4-5e04-5ad0-9af9-a17942617366', '{"ar": "كبير", "en": "Large"}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('f1af5ff2-4df3-5222-9d7b-7f6a9734b338', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "بانيه سوري موتزريلا", "en": "Pane with mozzarella, Syrian bread"}', 11, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('bac36a81-f409-53d0-9734-a85186715dbe', 'f1af5ff2-4df3-5222-9d7b-7f6a9734b338', '{"ar": "كبير", "en": "Large"}', 11000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('5afc7250-a6af-5a5f-af81-a53054ef39f4', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "استربس سوري", "en": "Strips, Syrian bread"}', 12, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('8e15b66e-1685-5030-b98d-5fe95aaf3007', '5afc7250-a6af-5a5f-af81-a53054ef39f4', '{"ar": "كبير", "en": "Large"}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('3eb81c14-4658-51af-891a-8871af4e608b', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "استربس سوري موتزريلا", "en": "Strips with mozzarella, Syrian bread"}', 13, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('6f2055e6-582c-56f4-8d6e-d30d9da9b206', '3eb81c14-4658-51af-891a-8871af4e608b', '{"ar": "كبير", "en": "Large"}', 11000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('849ca2c5-9bd0-569f-aaca-6e2bae0aea7b', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "بطاطس سوري", "en": "Fries sandwich, Syrian bread"}', 14, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('15155c4c-cdb0-5e5b-8260-854f41f45f8e', '849ca2c5-9bd0-569f-aaca-6e2bae0aea7b', '{"ar": "وسط", "en": "Medium"}', 4000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ad7c48f5-13b5-50e7-b709-ae4bde5cbb4d', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', 'c35173f4-87b0-5ebb-ac2b-0e6bf8d93506', '{"ar": "بطاطس موتزريلا", "en": "Fries and mozzarella sandwich"}', 15, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('5d0ff851-4624-59aa-9806-ae8a62809907', 'ad7c48f5-13b5-50e7-b709-ae4bde5cbb4d', '{"ar": "وسط", "en": "Medium"}', 5000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('59e6f7e9-ce0f-5ac0-a475-1027fd229ad5', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '0fc9735d-127e-5597-bde2-ef92ed4ddc05', '{"ar": "برجر جبنة", "en": "Cheeseburger"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('8bb24303-be78-59b2-95d4-683c59e9cd97', '59e6f7e9-ce0f-5ac0-a475-1027fd229ad5', '{}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('2e683fbc-3ce6-5312-a7dd-fc7f3ceadfbf', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '0fc9735d-127e-5597-bde2-ef92ed4ddc05', '{"ar": "برجر ميكس", "en": "Mix burger"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('127fe072-abea-5b93-afd5-7d75055af21f', '2e683fbc-3ce6-5312-a7dd-fc7f3ceadfbf', '{}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('3173232a-771b-51cd-a869-e5a719bf5a2c', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '0fc9735d-127e-5597-bde2-ef92ed4ddc05', '{"ar": "فرايد تشكن", "en": "Fried chicken sandwich"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('84a9f0b1-af27-5e06-bd49-bdf85faa2869', '3173232a-771b-51cd-a869-e5a719bf5a2c', '{}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('3c46c9d7-415f-5b9a-bcb7-e6f3cf7e4ee3', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '0fc9735d-127e-5597-bde2-ef92ed4ddc05', '{"ar": "فرايد تشكن دوبل", "en": "Double fried chicken sandwich"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('57622cd3-8065-5b7e-9de2-a84b3df34edd', '3c46c9d7-415f-5b9a-bcb7-e6f3cf7e4ee3', '{}', 12000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('aec65209-ec79-5872-b811-d46ac1c11434', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '0fc9735d-127e-5597-bde2-ef92ed4ddc05', '{"ar": "شاورما جامبو", "en": "Shawarma jumbo"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('44c6d8a3-7d60-50c1-9d06-995e7f3f8051', 'aec65209-ec79-5872-b811-d46ac1c11434', '{}', 7000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('a3f084bb-b3d9-543e-919b-08f003109160', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "شاورما فرنساوي كبير", "en": "Shawarma French sandwich, large"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('1050e215-e832-5086-8740-0ac3f37f9829', 'a3f084bb-b3d9-543e-919b-08f003109160', '{}', 8000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('85a542d7-885b-516c-8f31-69c816b58214', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "شاورما فرنساوي موتزريلا", "en": "Shawarma French sandwich with mozzarella"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('e437b59e-7afc-5da5-ac8c-ef3de5ac2ab2', '85a542d7-885b-516c-8f31-69c816b58214', '{}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('3e4f073e-9b2c-5ff9-a55f-edcb89078f93', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "شيش طاووق فرنساوي", "en": "Shish tawook French sandwich"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('dc537240-7e62-5f8b-a9dd-91759bcf2147', '3e4f073e-9b2c-5ff9-a55f-edcb89078f93', '{}', 8000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('2968da8b-ae45-5a48-b3e5-4af17ba46821', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "شيش طاووق فرنساوي موتزريلا", "en": "Shish tawook French sandwich with mozzarella"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('babe8d0a-3a0d-5dd2-bc84-284cd8929e79', '2968da8b-ae45-5a48-b3e5-4af17ba46821', '{}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('0dea7415-955c-5eb8-95b4-e13fea9b22e9', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "زنجر فرنساوي", "en": "Zinger French sandwich"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('44de5452-7452-5aaf-8b23-095325e51eca', '0dea7415-955c-5eb8-95b4-e13fea9b22e9', '{}', 8000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('269fec7f-b22f-5a10-af1f-ac8a24cd7a4d', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "زنجر فرنساوي موتزريلا", "en": "Zinger French sandwich with mozzarella"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d4ba1da0-e15a-5a7a-9217-06f7d62a7397', '269fec7f-b22f-5a10-af1f-ac8a24cd7a4d', '{}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('15ad6243-9b68-57eb-9fbb-810a48fd6111', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "كرسبي فرنساوي", "en": "Crispy French sandwich"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d8db33e0-bfc2-517e-9afa-d56033592954', '15ad6243-9b68-57eb-9fbb-810a48fd6111', '{}', 8000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('9a734924-6309-5e37-9e68-9c429a08c25a', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "كرسبي فرنساوي موتزريلا", "en": "Crispy French sandwich with mozzarella"}', 8, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('885212fa-b1d3-594e-8d5a-6fe41f234002', '9a734924-6309-5e37-9e68-9c429a08c25a', '{}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('9a2d6249-ffa0-58a9-bf58-5bdeab56a007', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "بانيه فرنساوي", "en": "Pane French sandwich"}', 9, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('410e87a3-b977-5639-8d5b-00096ed7fdf9', '9a2d6249-ffa0-58a9-bf58-5bdeab56a007', '{}', 8000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('1ce791b7-1847-532f-b841-4e9ab0b90d9d', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "بانيه فرنساوي موتزريلا", "en": "Pane French sandwich with mozzarella"}', 10, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('e2704062-dbe6-527c-8e11-3093615ec1b2', '1ce791b7-1847-532f-b841-4e9ab0b90d9d', '{}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('36f1a0b0-cebf-5258-89c6-59aea806604a', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "سوسيس فرنساوي", "en": "Sausage French sandwich"}', 11, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('4058c77a-77e0-5a5f-9e58-4f1211c0a962', '36f1a0b0-cebf-5258-89c6-59aea806604a', '{}', 7000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('fe5aef3f-4bfd-5113-9d68-b138070b3b80', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "بطاطس فرنساوي", "en": "Fries French sandwich"}', 12, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('6153b851-2b37-51d5-8b7b-2d440e8bec67', 'fe5aef3f-4bfd-5113-9d68-b138070b3b80', '{}', 5000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('3e7f0db0-7197-52a2-a10a-1c1c439c4516', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '839b5bec-ab8d-5fa8-b807-0ed56a8df632', '{"ar": "بطاطس فرنساوي موتزريلا", "en": "Fries French sandwich with mozzarella"}', 13, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('00de4eae-d769-5563-b3b9-cb02e289e7b5', '3e7f0db0-7197-52a2-a10a-1c1c439c4516', '{}', 6000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('02785342-9b65-5ff8-bd6c-713327e995ed', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة شاورما عربي", "en": "Arabic shawarma meal"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('dc562c86-f5e2-5898-8fbe-83f14110b923', '02785342-9b65-5ff8-bd6c-713327e995ed', '{}', 11000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ea26fe22-e65d-5a7e-8602-8666a83d018f', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة شاورما عربي دبل", "en": "Double Arabic shawarma meal"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d5c536e5-4e2c-5ee1-8b63-033dd06e4464', 'ea26fe22-e65d-5a7e-8602-8666a83d018f', '{}', 18000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('f43b386d-5761-5e9e-a9d5-2d076742064c', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة زنجر عربي", "en": "Arabic zinger meal"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('c86678ed-f6fc-5583-b6fa-dd111ad7d005', 'f43b386d-5761-5e9e-a9d5-2d076742064c', '{}', 12000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('c1150cb6-4e36-5798-b298-72ef6d59fcc1', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة زنجر عربي موتزريلا", "en": "Arabic zinger meal with mozzarella"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('68e6bf2f-692c-500e-ba88-9f459d3514ce', 'c1150cb6-4e36-5798-b298-72ef6d59fcc1', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('0dc9b1b5-7543-5c13-bd3e-b644111ac559', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة كرسبي عربي", "en": "Arabic crispy meal"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('84ab9eee-5f3a-576e-85eb-cafe49f15d39', '0dc9b1b5-7543-5c13-bd3e-b644111ac559', '{}', 12000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ae74441c-c1c5-56fd-91cf-8cb5f44491d5', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة كرسبي عربي موتزريلا", "en": "Arabic crispy meal with mozzarella"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('b0b4d7f0-3cfa-53bb-9316-2751012bcef7', 'ae74441c-c1c5-56fd-91cf-8cb5f44491d5', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('caf326fc-03e3-521d-a859-05f6ba3d5abe', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة بانيه عربي", "en": "Arabic pane meal"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f48cc6c2-83bc-5d38-9b01-85ba2dc8b8ee', 'caf326fc-03e3-521d-a859-05f6ba3d5abe', '{}', 12000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('f9cddf25-6d30-5d8c-bca2-cf4987af4b86', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة بانيه عربي موتزريلا", "en": "Arabic pane meal with mozzarella"}', 8, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('2b4755e6-2509-5250-b928-cbd5ab0ea9cc', 'f9cddf25-6d30-5d8c-bca2-cf4987af4b86', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('099cab2e-5728-5631-a4f2-06854d02ef54', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة شيش عربي", "en": "Arabic shish meal"}', 9, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('c1c64067-8e42-5508-9ac7-33a6224bc9ba', '099cab2e-5728-5631-a4f2-06854d02ef54', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('c0aefd40-25c9-5ded-8e3c-7a69f4652af7', '6c06baaa-f179-503e-b3e9-bdb01325fb7a', '7e3678f3-abc6-55b4-8f51-4a915c01b105', '{"ar": "وجبة شيش عربي موتزريلا", "en": "Arabic shish meal with mozzarella"}', 10, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('1567f69a-7a2b-5ef3-8b62-dae590432633', 'c0aefd40-25c9-5ded-8e3c-7a69f4652af7', '{}', 14000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;


-- ---------------------------------------------------------------------------
-- Ali's own login gets every surface on the test project, and the board gets
-- orders in the states it renders. Both are idempotent.
-- ---------------------------------------------------------------------------

-- Who gets the surfaces: the account matching his email or the phone in his
-- profile, and failing that the single account created in the last hour - his
-- users row appears the moment he signs in with Google, which happened after
-- this seed first ran. If more than one account was created in the last hour,
-- nothing is granted and the log says so.
create temp table seed_who on commit drop as
with match as (
  select u.id from users u
   where lower(btrim(u.email)) = lower(:'ali')
      or (:'ali_phone' <> ''
          and regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g')
              = regexp_replace(:'ali_phone', '[^0-9]', '', 'g'))
),
recent as (
  select u.id from auth.users u where u.created_at > now() - interval '1 hour'
)
select id from match
union
select id from recent
 where (select count(*) from match) = 0 and (select count(*) from recent) = 1;

-- an earlier run of this seed handed the roles to the only Google account it
-- could see, before his row existed; take them back from every Google account
-- that is not the one above
delete from vendor_staff s using users u
 where u.id = s.user_id and u.auth_provider = 'google'
   and u.id not in (select id from seed_who);
delete from user_roles r using users u
 where u.id = r.user_id and u.auth_provider = 'google' and r.role = 'admin'
   and u.id not in (select id from seed_who);

insert into user_roles (user_id, role, status, decided_at)
select w.id, r.role, 'approved', now()
  from seed_who w cross join (values ('customer'), ('admin')) as r(role)
on conflict (user_id, role) do update set status = 'approved', decided_at = now();

-- owner of every vendor this seed puts on the test project, so the vendor
-- board opens each real menu for editing
insert into vendor_staff (vendor_id, user_id, staff_role)
select v.id, w.id, 'owner'
  from seed_who w cross join vendors v
 where v.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby')
on conflict (vendor_id, user_id) do update set staff_role = 'owner';

commit;
