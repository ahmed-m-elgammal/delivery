-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Rokna Cafe.

begin;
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

commit;
