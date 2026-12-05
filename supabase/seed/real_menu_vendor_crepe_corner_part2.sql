-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Vendor crepe corner.

begin;
insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('b9022731-f7a2-5412-859b-c29bc16c430b', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "نوتيلا", "en": "Nutella"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('664538a0-f758-5bf0-88a7-12ea6e2be5a7', 'b9022731-f7a2-5412-859b-c29bc16c430b', '{}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('2f362518-94d1-5702-854c-db1e647edb5b', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "وايت شوكليت", "en": "White chocolate"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('b75c8bde-638a-5270-8b5a-393554868037', '2f362518-94d1-5702-854c-db1e647edb5b', '{}', 9500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('fbad94d3-b6bd-52f1-b4dc-d491e5f3d7d0', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "نوتيلا موز", "en": "Nutella banana"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('20387fef-a3f2-5ac4-a405-00b4b0f407c5', 'fbad94d3-b6bd-52f1-b4dc-d491e5f3d7d0', '{}', 9500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('dae3baec-2f32-5a8f-8ae1-a9fcbb456c2b', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "نوتيلا اوريو", "en": "Nutella Oreo"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('6b21a5a2-b10c-5db8-a48f-f4557e27756d', 'dae3baec-2f32-5a8f-8ae1-a9fcbb456c2b', '{}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('32a89105-2b2e-5c16-bd6a-974e0fda3221', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "نوتيلا فواكه", "en": "Nutella fruit"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('1dbfa8f5-183b-583a-b5a2-ce770b14e411', '32a89105-2b2e-5c16-bd6a-974e0fda3221', '{}', 10000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('78a4e657-2b80-572f-b756-f78e6167cece', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "نوتيلا رول فواكه", "en": "Nutella fruit roll"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('7e7ac22f-48ea-5d64-9b75-35e4547e9d70', '78a4e657-2b80-572f-b756-f78e6167cece', '{}', 10500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('39f1467f-6c75-5b19-a593-7ed6f2508471', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "نوتيلا جلاكسي", "en": "Nutella Galaxy"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('4c5696b6-1975-56b6-9d4a-6a874b772c50', '39f1467f-6c75-5b19-a593-7ed6f2508471', '{}', 12000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('201182e4-5473-5f0c-a87d-6499ebbf5710', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "نوتيلا رول جلاكسي", "en": "Nutella Galaxy roll"}', 8, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('a88ac9db-af14-5fb2-84b4-c8fff15b67d4', '201182e4-5473-5f0c-a87d-6499ebbf5710', '{}', 12500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('aa05f0ab-085d-51ec-8621-954d820bd6e2', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "بستاشيو رول", "en": "Pistachio roll"}', 9, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('79c27a75-7b3e-58ff-8bec-35b4846d6450', 'aa05f0ab-085d-51ec-8621-954d820bd6e2', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('f1f5fade-6270-5036-b215-9be0eccf4d3c', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', 'f0574481-c9c7-5595-8c89-d7550aa9449a', '{"ar": "لوتس رول", "en": "Lotus roll"}', 10, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('c9c5fd43-2949-5dd2-8cb6-215b67fe5bfb', 'f1f5fade-6270-5036-b215-9be0eccf4d3c', '{}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('7cf092a1-a72d-5054-ae29-d94ee0682ef7', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '0f8d9802-b99c-5000-a061-23605c7b2bfe', '{"ar": "باكيت بطاطس صغير", "en": "Small packet of fries"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('be2e5597-a979-5586-96bf-360d2f9b5c18', '7cf092a1-a72d-5054-ae29-d94ee0682ef7', '{}', 3000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('bf463028-6621-5062-ab99-08719de18e53', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '0f8d9802-b99c-5000-a061-23605c7b2bfe', '{"ar": "باكيت بطاطس كبير", "en": "Large packet of fries"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ae0b3697-a12f-53b7-914f-34e2fc5919fc', 'bf463028-6621-5062-ab99-08719de18e53', '{}', 4000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('35736fa7-ae42-53a2-87c0-0d0b980bba6f', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '0f8d9802-b99c-5000-a061-23605c7b2bfe', '{"ar": "باكيت بطاطس شيدر", "en": "Cheddar fries"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('b2ff2c2c-7f16-5dc2-81e5-59356e6bf835', '35736fa7-ae42-53a2-87c0-0d0b980bba6f', '{}', 5000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('16129783-9466-5eed-bf85-0c3f1ca40fb9', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '0f8d9802-b99c-5000-a061-23605c7b2bfe', '{"ar": "باكيت بطاطس شيدر هالبينو", "en": "Cheddar jalapeno fries"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('b0a26efc-d792-5b5c-93e9-67ef93ef4a63', '16129783-9466-5eed-bf85-0c3f1ca40fb9', '{}', 6000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6cdcaa07-a1bf-52fb-8bf0-38ca3b3de942', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '0f8d9802-b99c-5000-a061-23605c7b2bfe', '{"ar": "باكيت بطاطس تكساس", "en": "Texas fries"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('114ad7a4-b068-522f-8cdd-12ee91d0af9b', '6cdcaa07-a1bf-52fb-8bf0-38ca3b3de942', '{}', 5000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('1405c10b-7580-5f6e-89e6-e0e135f77cb0', '594dc6af-ad9e-5fbc-996c-c6faec36f1ae', '0f8d9802-b99c-5000-a061-23605c7b2bfe', '{"ar": "باكيت بطاطس شيدر / هالبينو / استربس", "en": "Cheddar, jalapeno or strips fries"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('a16400c9-ddef-5999-a668-8581eb9c5bec', '1405c10b-7580-5f6e-89e6-e0e135f77cb0', '{}', 8000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

commit;
