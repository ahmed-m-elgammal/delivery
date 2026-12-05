-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Vendor teby.

begin;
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
