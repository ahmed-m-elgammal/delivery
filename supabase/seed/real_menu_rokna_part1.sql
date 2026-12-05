-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Rokna Cafe.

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

commit;
