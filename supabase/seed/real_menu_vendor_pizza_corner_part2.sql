-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Vendor pizza corner.

begin;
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

commit;
