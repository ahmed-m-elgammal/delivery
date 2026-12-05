-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Rokna Cafe.

begin;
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

commit;
