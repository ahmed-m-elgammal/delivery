-- 0078: dish search. Finds by English and Arabic name, folds Arabic letter
-- variants, hides sold-out and draft-vendor dishes, filters open now. Rolls back.
reset role;
begin;

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('5ea00000-0000-4000-8000-0000000000b1', 'restaurant', 'sdish-open',
   '{"en": "Sdish Grill", "ar": "مشويات سديش"}', 'active', 'platform_riders'),
  ('5ea00000-0000-4000-8000-0000000000b2', 'restaurant', 'sdish-shut',
   '{"en": "Sdish Closed", "ar": "مغلق"}', 'active', 'platform_riders'),
  ('5ea00000-0000-4000-8000-0000000000b3', 'restaurant', 'sdish-draft',
   '{"en": "Sdish Draft", "ar": "مسودة"}', 'draft', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, is_active) values
  ('5ea00000-0000-4000-8000-0000000000a1', '5ea00000-0000-4000-8000-0000000000b1', 'Main', true),
  ('5ea00000-0000-4000-8000-0000000000a2', '5ea00000-0000-4000-8000-0000000000b2', 'Main', true);
-- open all day, every day, for the first vendor; no hours for the second.
-- 00:00 to 00:00 is the suite's idiom for around the clock: closes <= opens
-- runs to midnight and on, where 23:59 left a one-minute hole that made this
-- file fail whenever the suite ran in it.
insert into branch_hours (branch_id, weekday, opens, closes)
  select '5ea00000-0000-4000-8000-0000000000a1', d, time '00:00', time '00:00' from generate_series(0, 6) d;

insert into items (id, vendor_id, name, is_available) values
  ('5ea00000-0000-4000-8000-0000000000c1', '5ea00000-0000-4000-8000-0000000000b1', '{"en": "Zorbakoshari", "ar": "كشري زوربا"}', true),
  ('5ea00000-0000-4000-8000-0000000000c2', '5ea00000-0000-4000-8000-0000000000b2', '{"en": "Zorbakoshari bowl", "ar": "طبق"}', true),
  ('5ea00000-0000-4000-8000-0000000000c3', '5ea00000-0000-4000-8000-0000000000b3', '{"en": "Zorbakoshari draft"}', true),
  ('5ea00000-0000-4000-8000-0000000000c4', '5ea00000-0000-4000-8000-0000000000b1', '{"en": "Zorbakoshari soldout"}', false);
insert into item_variants (id, item_id, label, price, sort_order) values
  ('5ea00000-0000-4000-8000-0000000000d1', '5ea00000-0000-4000-8000-0000000000c1', '{"en": "Large"}', 9000, 2),
  ('5ea00000-0000-4000-8000-0000000000d2', '5ea00000-0000-4000-8000-0000000000c1', '{"en": "Small"}', 6000, 1),
  ('5ea00000-0000-4000-8000-0000000000d3', '5ea00000-0000-4000-8000-0000000000c2', '{"en": "One"}', 5000, 1),
  ('5ea00000-0000-4000-8000-0000000000d4', '5ea00000-0000-4000-8000-0000000000c3', '{"en": "One"}', 5000, 1),
  ('5ea00000-0000-4000-8000-0000000000d5', '5ea00000-0000-4000-8000-0000000000c4', '{"en": "One"}', 5000, 1);

select t_assert((select count(*) from search_dishes('zorbakoshari')) = 2,
  'finds live dishes of active vendors, not draft or sold-out ones');
select t_assert((select price from search_dishes('ZORBAKOSHARI') where item_id = '5ea00000-0000-4000-8000-0000000000c1') = 6000,
  'case is ignored and the cheapest variant is shown');
select t_assert((select (select variant_id from search_dishes('zorbakoshari') where item_id = '5ea00000-0000-4000-8000-0000000000c1')
  = '5ea00000-0000-4000-8000-0000000000d2'), 'the variant to order is the cheapest one');
select t_assert((select count(*) from search_dishes('زوربا')) = 1, 'finds by Arabic name');
select t_assert((select count(*) from search_dishes('كشرى زوربا')) = 1,
  'ya and alef maqsura are the same letter, and every word must match');
select t_assert((select count(*) from search_dishes('sdish grill zorbakoshari')) = 1,
  'a word can match the vendor name');
select t_assert((select is_open from search_dishes('zorbakoshari') where vendor_id = '5ea00000-0000-4000-8000-0000000000b1'),
  'the open vendor is open');
select t_assert(not (select is_open from search_dishes('zorbakoshari') where vendor_id = '5ea00000-0000-4000-8000-0000000000b2'),
  'a vendor with no hours is closed');
select t_assert((select count(*) from search_dishes('zorbakoshari', true)) = 1, 'open now filters out the closed vendor');
select t_assert((select count(*) from search_dishes('z')) = 0, 'one letter returns nothing');
select t_assert((select count(*) from search_dishes('')) = 0, 'an empty query returns nothing');
select t_assert((select count(*) from search_dishes('zorbakoshari', false, 1)) = 1, 'the limit applies');

rollback;
