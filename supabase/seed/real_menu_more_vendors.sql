-- The other three real menus Ali sent on 4 Dec 2026, so the customer home
-- list has more than one vendor: Pizza Corner, Crepe Corner and T.E.B.Y, each
-- with a Cairo branch, its own categories and the printed EGP prices from
-- web/tests/fixtures/menus/*.csv. English names are a translation of the
-- printed Arabic. Deterministic ids, so a re-run updates instead of duplicating.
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

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('e3813eb6-b209-5757-8285-2f90626fec53', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش بانيه حار", "en": "Spicy pane sandwich"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ac56d40e-ae57-5cb3-ae75-1a776bf1a727', 'e3813eb6-b209-5757-8285-2f90626fec53', '{}', 17000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('4a2375a7-bc45-5678-bc1a-1c89cbfa6dde', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش كرسبي", "en": "Crispy sandwich"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('7528f664-b908-564f-bdf9-018b6d12a4a4', '4a2375a7-bc45-5678-bc1a-1c89cbfa6dde', '{}', 18000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('a87b6aeb-27cb-5713-85dc-6d59b461c61c', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش مارجريتا", "en": "Margherita sandwich"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f224f405-8a29-5d58-ae1c-acfd5ae41083', 'a87b6aeb-27cb-5713-85dc-6d59b461c61c', '{}', 16500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('d5b77ce8-7291-507a-83cb-fc6f482f06ec', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش مشروم", "en": "Mushroom sandwich"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('52c61098-670f-5f0c-b248-314c65cb6439', 'd5b77ce8-7291-507a-83cb-fc6f482f06ec', '{}', 16500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('91590260-7f72-5f30-bf1e-801eca4ce401', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش خضراوات", "en": "Vegetable sandwich"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('2127d543-6a1d-5b71-8ca4-74f28beb4ca3', '91590260-7f72-5f30-bf1e-801eca4ce401', '{}', 17000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('213dc1c4-7279-53e3-92e8-1c2d082395ee', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش ميكس جبن", "en": "Mixed cheese sandwich"}', 7, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d71d2f93-7cd5-503c-817f-f26c1706fb0a', '213dc1c4-7279-53e3-92e8-1c2d082395ee', '{}', 18000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('15cad056-d147-518e-a85a-4813360df0d2', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش فراخ (شيش / شاورما)", "en": "Chicken sandwich (shish or shawarma)"}', 8, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('2fdf4606-7d8f-538b-a8d9-8b200f0c649a', '15cad056-d147-518e-a85a-4813360df0d2', '{}', 20000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('9bc504ab-fde4-56a0-98a9-a3be7a94689e', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش سوبر كرانشي", "en": "Super crunchy sandwich"}', 9, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('70d1291e-a240-54e1-ae12-aa1912f1556f', '9bc504ab-fde4-56a0-98a9-a3be7a94689e', '{}', 18000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('9eddbe16-113e-554f-a09f-c50562d1b00c', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش زنجر", "en": "Zinger sandwich"}', 10, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('fc9e6e68-e732-5560-8248-d0648b1bbecc', '9eddbe16-113e-554f-a09f-c50562d1b00c', '{}', 18500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('05a39186-278e-5178-bd73-feb2524fc367', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش ستربس", "en": "Strips sandwich"}', 11, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('64b04b24-1b78-5b83-b9c6-60bba794fc93', '05a39186-278e-5178-bd73-feb2524fc367', '{}', 18000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('0432d13a-94b2-5b95-ae11-edb60af31fc3', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش تشيكن باربيكيو", "en": "Chicken BBQ sandwich"}', 12, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('dd42ba35-31f4-5b47-a878-9bb1ddbf67b0', '0432d13a-94b2-5b95-ae11-edb60af31fc3', '{}', 20000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('5db0ecd7-c083-5c1d-b4d9-5cba39eeaca3', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش تشيكن بافلو", "en": "Chicken buffalo sandwich"}', 13, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('83a53cc9-9253-5c07-a029-87113f2c52a9', '5db0ecd7-c083-5c1d-b4d9-5cba39eeaca3', '{}', 19000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6818c673-c806-57c1-8902-a976fc297fe4', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش تشيكن رانش", "en": "Chicken ranch sandwich"}', 14, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('a326dbe7-9283-5e95-a557-688815ba521e', '6818c673-c806-57c1-8902-a976fc297fe4', '{}', 19000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ac63f9bb-ade9-5fab-b935-e7689f2789ff', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش كوردن بلو", "en": "Cordon bleu sandwich"}', 15, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f8770247-4c64-5f67-bf53-f4e11dcacc1d', 'ac63f9bb-ade9-5fab-b935-e7689f2789ff', '{}', 19500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6fea6476-782b-512c-bd93-057c02661e07', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش ميكس فراخ", "en": "Mixed chicken sandwich"}', 16, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('2e63abb7-2633-5f91-918d-52b597457fa0', '6fea6476-782b-512c-bd93-057c02661e07', '{}', 21000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6df93db1-4500-524d-87af-ce503dd8efa7', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش مفروم", "en": "Minced beef sandwich"}', 17, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('fa9d4957-3fe1-57ec-94e5-b2f0bb14248f', '6df93db1-4500-524d-87af-ce503dd8efa7', '{}', 18500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('01c3f135-5c0d-5f2d-bcde-83723f0ad12b', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش سوسيس", "en": "Sausage sandwich"}', 18, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('82afdd70-a610-59b4-a41a-dd7b3d46bc7f', '01c3f135-5c0d-5f2d-bcde-83723f0ad12b', '{}', 17500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('791d7d13-8096-5d6c-b5a0-beb1d92bed95', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش سجق", "en": "Sogok sandwich"}', 19, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d1f7a415-05e6-5b19-bdd9-ee651835488d', '791d7d13-8096-5d6c-b5a0-beb1d92bed95', '{}', 18500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('87f08219-e788-57c2-9f04-9f86cbcae193', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش بسطرمة", "en": "Pastrami sandwich"}', 20, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('a09de7f5-fac5-5bfe-8132-40199e2c194a', '87f08219-e788-57c2-9f04-9f86cbcae193', '{}', 19500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('13fd00da-51a9-55fe-941f-860f296817f1', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش تونا", "en": "Tuna sandwich"}', 21, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('304353cf-2d32-5fa8-b507-bc3c250f8f9c', '13fd00da-51a9-55fe-941f-860f296817f1', '{}', 18500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('5075d317-11ff-5ead-8c7d-ea4fbe115fcf', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش ميكس لحوم", "en": "Mixed meat sandwich"}', 22, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d01b648c-e123-52f7-a933-d3fcdacdfd8d', '5075d317-11ff-5ead-8c7d-ea4fbe115fcf', '{}', 22000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('93f840b0-bb6f-52ee-9d6d-76e06c9379bc', 'cee72023-f634-569d-9dd0-78cd81014b7c', '8627342b-aa85-555e-a256-2d313c2a4d0d', '{"ar": "ساندوتش جمبري", "en": "Shrimp sandwich"}', 23, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ecc79378-c66e-55ff-82f5-c9e3e02644e9', '93f840b0-bb6f-52ee-9d6d-76e06c9379bc', '{}', 23000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('3fb4aaee-52ed-5b08-acd4-bea2d28173b5', 'cee72023-f634-569d-9dd0-78cd81014b7c', '54b1d0af-7bbb-5e05-a731-475ab9e22d15', '{"ar": "حشو اطراف موتزريلا", "en": "Mozzarella crust stuffing"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('af8a40a4-a4ff-5595-a515-736e722a82db', '3fb4aaee-52ed-5b08-acd4-bea2d28173b5', '{"ar": "وسط", "en": "Medium"}', 3500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0d0de52d-d5f2-5f56-8296-e95a8fb64e16', '3fb4aaee-52ed-5b08-acd4-bea2d28173b5', '{"ar": "كبير", "en": "Large"}', 4000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('e3d94612-7de3-5c24-aa11-379b75c6ede1', 'cee72023-f634-569d-9dd0-78cd81014b7c', '54b1d0af-7bbb-5e05-a731-475ab9e22d15', '{"ar": "حشو اطراف سوسيس", "en": "Sausage crust stuffing"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('dde57a68-52bf-5cc6-bc80-1f8a1fa3ca63', 'e3d94612-7de3-5c24-aa11-379b75c6ede1', '{"ar": "وسط", "en": "Medium"}', 4000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('be0bca49-27c8-5be4-97f6-52c01ed53050', 'e3d94612-7de3-5c24-aa11-379b75c6ede1', '{"ar": "كبير", "en": "Large"}', 4500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('a79d5ec6-503c-56de-ba08-607b7fac2286', 'cee72023-f634-569d-9dd0-78cd81014b7c', '54b1d0af-7bbb-5e05-a731-475ab9e22d15', '{"ar": "أي اضافات بيتزا", "en": "Any pizza extras"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('b5288ac6-9e0a-5a4b-8788-335aca1bfc82', 'a79d5ec6-503c-56de-ba08-607b7fac2286', '{}', 3000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('17b0e6a1-624d-56d7-a9f8-5cb6c29176f2', 'cee72023-f634-569d-9dd0-78cd81014b7c', '54b1d0af-7bbb-5e05-a731-475ab9e22d15', '{"ar": "بيتزا على هواك", "en": "Build-your-own pizza"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('fefae57d-728e-5742-809f-f5efaa6e42bf', '17b0e6a1-624d-56d7-a9f8-5cb6c29176f2', '{}', 22000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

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

insert into vendors (id, type_code, slug, name, description, status,
                     supports_pickup, supports_delivery, attributes)
values ('b2b375a6-f147-572f-8acf-71a8752a417f', 'restaurant', 'teby', '{"ar": "تيبي", "en": "T.E.B.Y"}', '{"ar": "رولات بطاطس ولحوم", "en": "Potato and meat rolls"}', 'active', true, true,
        '{"seed": "real-menu-test", "source": "teby.csv"}')
on conflict (slug) do update
  set name = excluded.name, description = excluded.description, status = 'active',
      supports_pickup = true, supports_delivery = true, attributes = excluded.attributes;

insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min, location, is_active)
values ('d5bfc3e2-af1a-5dc3-a110-535fe23710b8', 'b2b375a6-f147-572f-8acf-71a8752a417f', 'Nasr City', 'Nasr City, Cairo (seed location, not a verified storefront)', array['+20224567890'], 15,
        ST_GeogFromText('SRID=4326;POINT(30.056 31.34)'), true)
on conflict (id) do update
  set name = excluded.name, address = excluded.address, prep_time_min = excluded.prep_time_min,
      location = excluded.location, is_active = true;

delete from branch_hours where branch_id = 'd5bfc3e2-af1a-5dc3-a110-535fe23710b8';
insert into branch_hours (branch_id, weekday, opens, closes)
select 'd5bfc3e2-af1a-5dc3-a110-535fe23710b8', w, time '00:00', time '00:00' from generate_series(0, 6) w;

insert into categories (id, vendor_id, name, sort_order) values ('4a30f854-12b0-526d-b9c0-7432e38dd3d2', 'b2b375a6-f147-572f-8acf-71a8752a417f', '{"ar": "رولات البطاطس", "en": "Potato rolls"}', 1)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('94e2ce0a-adcf-5464-a830-6d5824ca831a', 'b2b375a6-f147-572f-8acf-71a8752a417f', '{"ar": "رول اللحوم", "en": "Meat rolls"}', 2)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into categories (id, vendor_id, name, sort_order) values ('a4497c8a-2544-56bc-9e5c-c28587822b25', 'b2b375a6-f147-572f-8acf-71a8752a417f', '{"ar": "الإضافات", "en": "Extras"}', 3)
on conflict (id) do update set name = excluded.name, sort_order = excluded.sort_order, is_active = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ef204f80-171e-557b-8b24-9e5edbad88fa', 'b2b375a6-f147-572f-8acf-71a8752a417f', '4a30f854-12b0-526d-b9c0-7432e38dd3d2', '{"ar": "ساندوتش رول بطاطس", "en": "Potato roll sandwich"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('d6bdf962-f3dd-5f40-9279-555d35c2d0bf', 'ef204f80-171e-557b-8b24-9e5edbad88fa', '{"ar": "وسط", "en": "Medium"}', 2000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('da2d5c96-25bc-5ef2-a114-e250f2c27d81', 'ef204f80-171e-557b-8b24-9e5edbad88fa', '{"ar": "كبير", "en": "Large"}', 3000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6e12bb2d-e14b-5d47-8b9e-139ea3b536c2', 'b2b375a6-f147-572f-8acf-71a8752a417f', '4a30f854-12b0-526d-b9c0-7432e38dd3d2', '{"ar": "ساندوتش رول بطاطس كبير", "en": "Large potato roll sandwich"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('7727640e-7905-548e-a496-fd968548c405', '6e12bb2d-e14b-5d47-8b9e-139ea3b536c2', '{"ar": "وسط", "en": "Medium"}', 5000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f4408ac6-3def-50a8-9af5-5948b69d7438', '6e12bb2d-e14b-5d47-8b9e-139ea3b536c2', '{"ar": "كبير", "en": "Large"}', 6000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('86233499-c2d1-57e7-a72d-f37b135f6ced', 'b2b375a6-f147-572f-8acf-71a8752a417f', '4a30f854-12b0-526d-b9c0-7432e38dd3d2', '{"ar": "ساندوتش رول بطاطس رومي", "en": "Potato roll with roumi cheese"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('8e0a6b39-9966-5e63-af0a-0c8da6284def', '86233499-c2d1-57e7-a72d-f37b135f6ced', '{"ar": "وسط", "en": "Medium"}', 4000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('10c715a7-0d6a-5341-96a4-0fd8e4e28327', '86233499-c2d1-57e7-a72d-f37b135f6ced', '{"ar": "كبير", "en": "Large"}', 5000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('c563109f-58ee-50f8-9955-bd9744890a73', 'b2b375a6-f147-572f-8acf-71a8752a417f', '4a30f854-12b0-526d-b9c0-7432e38dd3d2', '{"ar": "ساندوتش رول بطاطس شيدر", "en": "Potato roll with cheddar"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('8faeea7a-bff6-5f84-9586-2259910baffd', 'c563109f-58ee-50f8-9955-bd9744890a73', '{"ar": "وسط", "en": "Medium"}', 3000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('e4aa6782-674e-50bb-bef8-5d8d8688e289', 'c563109f-58ee-50f8-9955-bd9744890a73', '{"ar": "كبير", "en": "Large"}', 4000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('1f7a64c0-c588-5bcb-bc2c-a0921fdb9913', 'b2b375a6-f147-572f-8acf-71a8752a417f', '4a30f854-12b0-526d-b9c0-7432e38dd3d2', '{"ar": "ساندوتش رول بطاطس موتزاريلا", "en": "Potato roll with mozzarella"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0331bbee-fa56-5ad0-a8c0-f00e4c4dfe4d', '1f7a64c0-c588-5bcb-bc2c-a0921fdb9913', '{"ar": "وسط", "en": "Medium"}', 4000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('cdba02be-e221-574e-8254-7d18c138b6d0', '1f7a64c0-c588-5bcb-bc2c-a0921fdb9913', '{"ar": "كبير", "en": "Large"}', 5000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('d22c80e8-1283-5bcf-86d6-5cee34d5e34e', 'b2b375a6-f147-572f-8acf-71a8752a417f', '4a30f854-12b0-526d-b9c0-7432e38dd3d2', '{"ar": "ساندوتش رول بطاطس ميكس جبن", "en": "Potato roll with mixed cheese"}', 6, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('5930d985-8585-5b06-a72d-4f1064fd0b96', 'd22c80e8-1283-5bcf-86d6-5cee34d5e34e', '{"ar": "وسط", "en": "Medium"}', 4500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('ed1e11a4-f7be-55e9-8412-53d468b719bf', 'd22c80e8-1283-5bcf-86d6-5cee34d5e34e', '{"ar": "كبير", "en": "Large"}', 5500, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ec35151d-df70-554b-b4a1-11b06d96a0ba', 'b2b375a6-f147-572f-8acf-71a8752a417f', '94e2ce0a-adcf-5464-a830-6d5824ca831a', '{"ar": "رول لحوم برجر", "en": "Beef burger roll"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('e4920a26-e7a6-5e54-869d-506b13e35926', 'ec35151d-df70-554b-b4a1-11b06d96a0ba', '{"ar": "وسط", "en": "Medium"}', 6000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('feb8ae0c-f2f7-5ee7-864e-8f7c338a7688', 'ec35151d-df70-554b-b4a1-11b06d96a0ba', '{"ar": "كبير", "en": "Large"}', 7000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('898de903-bfb6-5c3d-ba60-7179512433d0', 'b2b375a6-f147-572f-8acf-71a8752a417f', '94e2ce0a-adcf-5464-a830-6d5824ca831a', '{"ar": "رول لحوم سوسيس", "en": "Sausage roll"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('402a5f63-648b-573b-ac49-0cf8da76b7c2', '898de903-bfb6-5c3d-ba60-7179512433d0', '{"ar": "وسط", "en": "Medium"}', 6000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('0354f8e8-fb34-572c-989c-84fdc2c9c249', '898de903-bfb6-5c3d-ba60-7179512433d0', '{"ar": "كبير", "en": "Large"}', 7000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('ee3bb9bd-b28d-5603-87d5-7e211901d5fc', 'b2b375a6-f147-572f-8acf-71a8752a417f', '94e2ce0a-adcf-5464-a830-6d5824ca831a', '{"ar": "رول لحوم ميكس", "en": "Mixed meat roll"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('90f320ca-579f-5564-9bcf-e0177a5337e8', 'ee3bb9bd-b28d-5603-87d5-7e211901d5fc', '{"ar": "وسط", "en": "Medium"}', 9000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('e51a5872-4aba-5959-b016-93d74f712351', 'ee3bb9bd-b28d-5603-87d5-7e211901d5fc', '{"ar": "كبير", "en": "Large"}', 10000, 2, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('2c434d4e-d734-5a6c-bfe8-2c974c02bbf9', 'b2b375a6-f147-572f-8acf-71a8752a417f', 'a4497c8a-2544-56bc-9e5c-c28587822b25', '{"ar": "باكيت بطاطس", "en": "Packet of fries"}', 1, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('4f42e885-4fd1-5c83-b79d-17cc0f33bd22', '2c434d4e-d734-5a6c-bfe8-2c974c02bbf9', '{}', 1500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('e2b0fa4b-88d6-5dd4-b837-d2f3b8e7ef31', 'b2b375a6-f147-572f-8acf-71a8752a417f', 'a4497c8a-2544-56bc-9e5c-c28587822b25', '{"ar": "باكيت بطاطس شيدر", "en": "Cheddar fries"}', 2, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('2a167533-aea0-5e9f-b839-83ba91bc0b30', 'e2b0fa4b-88d6-5dd4-b837-d2f3b8e7ef31', '{}', 2500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('2486164f-aab0-5663-ad5c-3e1413eddfcc', 'b2b375a6-f147-572f-8acf-71a8752a417f', 'a4497c8a-2544-56bc-9e5c-c28587822b25', '{"ar": "صوص رانش", "en": "Ranch sauce"}', 3, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('37902776-101f-53c7-9381-8f99a7391375', '2486164f-aab0-5663-ad5c-3e1413eddfcc', '{}', 2000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('6e829853-f174-50d4-8a7f-bb69ffce0521', 'b2b375a6-f147-572f-8acf-71a8752a417f', 'a4497c8a-2544-56bc-9e5c-c28587822b25', '{"ar": "صوص شيدر", "en": "Cheddar sauce"}', 4, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('f043feed-2551-5d03-be71-fe5c9a59972c', '6e829853-f174-50d4-8a7f-bb69ffce0521', '{}', 2000, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

insert into items (id, vendor_id, category_id, name, sort_order, is_available, attributes)
values ('8428e781-c0ef-576b-9b8b-41867c034d95', 'b2b375a6-f147-572f-8acf-71a8752a417f', 'a4497c8a-2544-56bc-9e5c-c28587822b25', '{"ar": "مخلل", "en": "Pickles"}', 5, true, '{"seed": "real-menu-test"}')
on conflict (id) do update
  set category_id = excluded.category_id, name = excluded.name,
      sort_order = excluded.sort_order, is_available = true, deleted_at = null;

insert into item_variants (id, item_id, label, price, sort_order, is_available)
values ('c964c816-d29b-53fd-99d6-7c340165705b', '8428e781-c0ef-576b-9b8b-41867c034d95', '{}', 500, 1, true)
on conflict (id) do update set label = excluded.label, price = excluded.price, is_available = true;

commit;
