-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Vendor pizza corner.

begin;
insert into vendors (id, type_code, slug, name, description, status,
                     supports_pickup, supports_delivery, attributes)
values ('cee72023-f634-569d-9dd0-78cd81014b7c', 'restaurant', 'pizza-corner', '{"ar": "بيتزا كورنر", "en": "Pizza Corner"}', '{"ar": "بيتزا وساندوتشات بيتزا", "en": "Pizza and pizza sandwiches"}', 'active', true, true,
        '{"seed": "real-menu-test", "source": "pizzacorner.csv"}')
on conflict (slug) do update
  set name = excluded.name, description = excluded.description, status = 'active',
      supports_pickup = true, supports_delivery = true, attributes = excluded.attributes;

insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min, location, is_active)
values ('bc113970-ad71-5831-99c6-b53e7891ddb3', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'Heliopolis', 'Heliopolis, Cairo (seed location, not a verified storefront)', array['+20224567890'], 25,
        ST_GeogFromText('SRID=4326;POINT(30.0915 31.3272)'), true)
on conflict (id) do update
  set name = excluded.name, address = excluded.address, prep_time_min = excluded.prep_time_min,
      location = excluded.location, is_active = true;

delete from branch_hours where branch_id = 'bc113970-ad71-5831-99c6-b53e7891ddb3';
insert into branch_hours (branch_id, weekday, opens, closes)
select 'bc113970-ad71-5831-99c6-b53e7891ddb3', w, time '00:00', time '00:00' from generate_series(0, 6) w;

insert into categories (id, vendor_id, name, sort_order) values ('d11498a6-e9f6-583d-b3ec-df07a8bc5ca8', 'cee72023-f634-569d-9dd0-78cd81014b7c', '{"ar": "بيتزا", "en": "Pizza"}', 1)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('8627342b-aa85-555e-a256-2d313c2a4d0d', 'cee72023-f634-569d-9dd0-78cd81014b7c', '{"ar": "ساندوتش بيتزا", "en": "Pizza sandwiches"}', 2)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('54b1d0af-7bbb-5e05-a731-475ab9e22d15', 'cee72023-f634-569d-9dd0-78cd81014b7c', '{"ar": "إضافات", "en": "Extras"}', 3)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('24043496-4195-56ca-8536-e2792ed6266d', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا مارجريتا", "en": "Margherita pizza"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0f72a5b8-ffff-569b-9fb8-b1fedc666b8e', '24043496-4195-56ca-8536-e2792ed6266d', '{"ar": "وسط", "en": "Medium"}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d8d968ab-a5d2-50e4-a377-04ae744552d8', '24043496-4195-56ca-8536-e2792ed6266d', '{"ar": "كبير", "en": "Large"}', 16500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6826ab44-3970-5fe2-89de-cd4f613ea155', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا مشروم", "en": "Mushroom pizza"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('051d281e-0000-593f-9463-a6e60f4ef2eb', '6826ab44-3970-5fe2-89de-cd4f613ea155', '{"ar": "وسط", "en": "Medium"}', 13000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('1ba81110-3e42-5e13-879b-2c9ce1731b51', '6826ab44-3970-5fe2-89de-cd4f613ea155', '{"ar": "كبير", "en": "Large"}', 16500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('d705028d-1f64-5a3b-87b5-f0d63fc5530c', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا خضراوات", "en": "Vegetable pizza"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('b86acb62-798f-5dfe-8462-4a760124054e', 'd705028d-1f64-5a3b-87b5-f0d63fc5530c', '{"ar": "وسط", "en": "Medium"}', 13500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('c092e5ff-f846-532a-aa95-1c050b6ae90a', 'd705028d-1f64-5a3b-87b5-f0d63fc5530c', '{"ar": "كبير", "en": "Large"}', 17000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('173d299b-bca1-584d-929f-343da597f530', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا ميكس جبن", "en": "Mixed cheese pizza"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d6d69eb5-ab7a-5e1f-903d-f37c16fafbaf', '173d299b-bca1-584d-929f-343da597f530', '{"ar": "وسط", "en": "Medium"}', 14500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('a35474ee-678b-5149-af12-e85ccaae8994', '173d299b-bca1-584d-929f-343da597f530', '{"ar": "كبير", "en": "Large"}', 18000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ad7fe470-b582-59be-a075-977b61fe7f52', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا فراخ (شيش / شاورما)", "en": "Chicken pizza (shish or shawarma)"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('9d6bbff9-5336-5f33-90a9-57d3cd9054b6', 'ad7fe470-b582-59be-a075-977b61fe7f52', '{"ar": "وسط", "en": "Medium"}', 16500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('5a3906c4-da2a-5e50-a456-8af7d29965f6', 'ad7fe470-b582-59be-a075-977b61fe7f52', '{"ar": "كبير", "en": "Large"}', 20000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('476294f2-defa-555c-9449-22ee53a3fb48', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا كرسبي", "en": "Crispy chicken pizza"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('e24299d1-20b8-5879-a8a6-07228c233eec', '476294f2-defa-555c-9449-22ee53a3fb48', '{"ar": "وسط", "en": "Medium"}', 14000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('aed2f2cb-d1b3-5625-883a-b321df2e942a', '476294f2-defa-555c-9449-22ee53a3fb48', '{"ar": "كبير", "en": "Large"}', 17500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('0af282dd-ff9a-5592-ad7c-96ecc1cfca51', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا سوبر كرانشي", "en": "Super crunchy pizza"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('efa1e726-ec00-572a-b42c-cf3e35f10961', '0af282dd-ff9a-5592-ad7c-96ecc1cfca51', '{"ar": "وسط", "en": "Medium"}', 15000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f6d4dfd7-4212-542b-b422-959ac7edb3e0', '0af282dd-ff9a-5592-ad7c-96ecc1cfca51', '{"ar": "كبير", "en": "Large"}', 18000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('c7533e9e-38a3-546e-bd36-7ea464eef907', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا زنجر", "en": "Zinger pizza"}', 8, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('4f9d3b98-7814-5bea-a78f-104bce87260b', 'c7533e9e-38a3-546e-bd36-7ea464eef907', '{"ar": "وسط", "en": "Medium"}', 15000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('51f8613d-21d4-5a13-980d-5c39665134bb', 'c7533e9e-38a3-546e-bd36-7ea464eef907', '{"ar": "كبير", "en": "Large"}', 18500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('09c46139-e012-56b6-a0cc-524d92f18af4', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا ستربس", "en": "Strips pizza"}', 9, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('6797637b-9ac7-5ce6-b8e1-fea99b8ec83b', '09c46139-e012-56b6-a0cc-524d92f18af4', '{"ar": "وسط", "en": "Medium"}', 14500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0695e189-4e67-5166-a5e8-e24a18cfefbb', '09c46139-e012-56b6-a0cc-524d92f18af4', '{"ar": "كبير", "en": "Large"}', 18000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('099f2134-b882-5e45-92a2-7004fa893969', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا تشيكن باربيكيو", "en": "Chicken BBQ pizza"}', 10, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('edfb1e96-a18a-591c-bf49-1e7948a94cbb', '099f2134-b882-5e45-92a2-7004fa893969', '{"ar": "وسط", "en": "Medium"}', 16500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0c769377-e679-5e4e-b557-4c412d461d18', '099f2134-b882-5e45-92a2-7004fa893969', '{"ar": "كبير", "en": "Large"}', 20000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('5d726e19-6eb7-5563-9bdc-aa09590a7a00', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا تشيكن بافلو", "en": "Chicken buffalo pizza"}', 11, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('794d8f37-fab1-5ef3-b8ae-2c8fe1fc2922', '5d726e19-6eb7-5563-9bdc-aa09590a7a00', '{"ar": "وسط", "en": "Medium"}', 15500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('c21f5d0a-5574-5408-9971-9b72ff632c1b', '5d726e19-6eb7-5563-9bdc-aa09590a7a00', '{"ar": "كبير", "en": "Large"}', 19000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('e518d67c-ddcc-5faf-8a03-f138fbc788b0', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا تشيكن رانش", "en": "Chicken ranch pizza"}', 12, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('4dabb6c3-998b-56de-bd16-1a6dca801c78', 'e518d67c-ddcc-5faf-8a03-f138fbc788b0', '{"ar": "وسط", "en": "Medium"}', 17000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0164a2ea-d18c-5eed-9674-dbe90a7228f6', 'e518d67c-ddcc-5faf-8a03-f138fbc788b0', '{"ar": "كبير", "en": "Large"}', 20500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('39db8b25-3991-5639-817e-41a928937abb', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا كوردن بلو", "en": "Cordon bleu pizza"}', 13, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d2706689-77f3-5006-9641-8f55173187a0', '39db8b25-3991-5639-817e-41a928937abb', '{"ar": "وسط", "en": "Medium"}', 16000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('45772083-5dde-5df5-bb7d-bcb891d6ef5a', '39db8b25-3991-5639-817e-41a928937abb', '{"ar": "كبير", "en": "Large"}', 19500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('5b4bfe7b-f59f-5be9-81cb-b6bd0dbfe4da', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا ميكس فراخ", "en": "Mixed chicken pizza"}', 14, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('e3ac81ca-768b-5dda-9cb9-b5b9e3356100', '5b4bfe7b-f59f-5be9-81cb-b6bd0dbfe4da', '{"ar": "وسط", "en": "Medium"}', 17000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('30287818-c6ee-500a-add9-f1d2d5b6278f', '5b4bfe7b-f59f-5be9-81cb-b6bd0dbfe4da', '{"ar": "كبير", "en": "Large"}', 21000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('c4dd8179-cb8e-5e69-bafc-b99b14f97c4c', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا مفروم", "en": "Minced beef pizza"}', 15, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('c90efb0d-26af-5316-b7d1-097f64b90c3d', 'c4dd8179-cb8e-5e69-bafc-b99b14f97c4c', '{"ar": "وسط", "en": "Medium"}', 15000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('75a64be1-04c6-5164-aaf3-662ee11a07b7', 'c4dd8179-cb8e-5e69-bafc-b99b14f97c4c', '{"ar": "كبير", "en": "Large"}', 18500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('7143cde6-c9bc-503b-94aa-807172c65a4b', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا سوسيس", "en": "Sausage pizza"}', 16, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ec76456d-4270-5b2f-9d13-b7db5d9d2dc8', '7143cde6-c9bc-503b-94aa-807172c65a4b', '{"ar": "وسط", "en": "Medium"}', 14000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('6d2c9859-ab7d-5cf8-b522-2c6652af235d', '7143cde6-c9bc-503b-94aa-807172c65a4b', '{"ar": "كبير", "en": "Large"}', 17500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('2bea6c80-dd7c-559c-aa5c-0ab7bc103809', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا سجق", "en": "Sogok pizza"}', 17, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('e738a967-c999-590e-abfb-df9a89ac9dbe', '2bea6c80-dd7c-559c-aa5c-0ab7bc103809', '{"ar": "وسط", "en": "Medium"}', 15000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('9beee40c-01be-5888-9afe-be5f502cb5b7', '2bea6c80-dd7c-559c-aa5c-0ab7bc103809', '{"ar": "كبير", "en": "Large"}', 18500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('a9f8efaf-309f-59e8-9e06-0d2c79491545', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا بسطرمة", "en": "Pastrami pizza"}', 18, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('2c113f5a-1504-52b4-ad54-14afcd9636e2', 'a9f8efaf-309f-59e8-9e06-0d2c79491545', '{"ar": "وسط", "en": "Medium"}', 15500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('95a484ab-d373-55f6-a21e-83ade6ff43e8', 'a9f8efaf-309f-59e8-9e06-0d2c79491545', '{"ar": "كبير", "en": "Large"}', 19500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ee6db4ef-4d94-534d-a207-bc79dc31b2b4', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا تونا", "en": "Tuna pizza"}', 19, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d71f560c-f0f6-5259-9ef8-1be176a88f06', 'ee6db4ef-4d94-534d-a207-bc79dc31b2b4', '{"ar": "وسط", "en": "Medium"}', 15000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d3bef093-2fab-54f8-bb46-05456c99e7c4', 'ee6db4ef-4d94-534d-a207-bc79dc31b2b4', '{"ar": "كبير", "en": "Large"}', 18500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('1c7782e9-396b-5f33-b095-434b3288c90a', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا ميكس لحوم", "en": "Mixed meat pizza"}', 20, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f30b29f4-54ee-5c30-8925-ecbdd3b7d0eb', '1c7782e9-396b-5f33-b095-434b3288c90a', '{"ar": "وسط", "en": "Medium"}', 17500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('de2fb900-facf-5c84-b1cb-313d9568b05d', '1c7782e9-396b-5f33-b095-434b3288c90a', '{"ar": "كبير", "en": "Large"}', 22000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('36b52e51-bdd1-54b6-a6f7-ad5e202972fc', 'cee72023-f634-569d-9dd0-78cd81014b7c', 'd11498a6-e9f6-583d-b3ec-df07a8bc5ca8', '{"ar": "بيتزا جمبري", "en": "Shrimp pizza"}', 21, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('4c302478-cac8-576c-a214-585f34962276', '36b52e51-bdd1-54b6-a6f7-ad5e202972fc', '{"ar": "وسط", "en": "Medium"}', 19000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('00c40b63-a8e5-5dd0-b19c-deed00b54a2f', '36b52e51-bdd1-54b6-a6f7-ad5e202972fc', '{"ar": "كبير", "en": "Large"}', 23000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('eb836404-0d47-5c65-91cb-0baa70ac781b', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش بانيه", "en": "Pane sandwich"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('9032d941-dff5-5a66-987f-1661f0da89ea', 'eb836404-0d47-5c65-91cb-0baa70ac781b', '{}', 17000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

commit;
