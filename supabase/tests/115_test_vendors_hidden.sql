-- 0159: a test vendor never reaches a customer. A vendor flagged is_test is
-- off the customer list, off its own page and out of dish search, while an
-- ordinary vendor next to it stays. Rolls back.
reset role;
begin;

insert into vendors (id, type_code, slug, name, status, is_test) values
  ('c1150000-0000-4000-8000-0000000000b1', 'restaurant', 'tv-live',
   '{"en": "Tv Live"}', 'active', false),
  ('c1150000-0000-4000-8000-0000000000b2', 'restaurant', 'tv-test',
   '{"en": "Tv Test Kitchen"}', 'active', true);
insert into vendor_branches (id, vendor_id, name, is_active) values
  ('c1150000-0000-4000-8000-0000000000a1', 'c1150000-0000-4000-8000-0000000000b1', 'Main', true),
  ('c1150000-0000-4000-8000-0000000000a2', 'c1150000-0000-4000-8000-0000000000b2', 'Main', true);
-- both open all day, every day: only the flag can keep one of them out
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, d, time '00:00', time '23:59'
    from vendor_branches b
    cross join generate_series(0, 6) d
   where b.id in ('c1150000-0000-4000-8000-0000000000a1',
                  'c1150000-0000-4000-8000-0000000000a2');
insert into items (id, vendor_id, name, is_available) values
  ('c1150000-0000-4000-8000-0000000000c1', 'c1150000-0000-4000-8000-0000000000b1',
   '{"en": "Tvshakshuka"}', true),
  ('c1150000-0000-4000-8000-0000000000c2', 'c1150000-0000-4000-8000-0000000000b2',
   '{"en": "Tvshakshuka test"}', true);
insert into item_variants (id, item_id, label, price, sort_order) values
  ('c1150000-0000-4000-8000-0000000000d1', 'c1150000-0000-4000-8000-0000000000c1', '{"en": "One"}', 5000, 1),
  ('c1150000-0000-4000-8000-0000000000d2', 'c1150000-0000-4000-8000-0000000000c2', '{"en": "One"}', 5000, 1);

select t_assert(exists (select 1 from catalog_vendor_cards()
  where vendor_id = 'c1150000-0000-4000-8000-0000000000b1'),
  'an ordinary active vendor is on the customer list');
select t_assert(not exists (select 1 from catalog_vendor_cards()
  where vendor_id = 'c1150000-0000-4000-8000-0000000000b2'),
  'a test vendor is not on the customer list');
select t_assert(not exists (select 1 from catalog_vendor_cards('c1150000-0000-4000-8000-0000000000b2')),
  'and its own page cannot be opened from the app either');
select t_assert(exists (select 1 from catalog_vendor_cards('c1150000-0000-4000-8000-0000000000b1')),
  'an ordinary vendor page still opens');

select t_assert(exists (select 1 from search_dishes('tvshakshuka')
  where vendor_id = 'c1150000-0000-4000-8000-0000000000b1'),
  'an ordinary vendor''s dish is found by search');
select t_assert(not exists (select 1 from search_dishes('tvshakshuka')
  where vendor_id = 'c1150000-0000-4000-8000-0000000000b2'),
  'a test vendor''s dish is not');

-- the flag is the switch, not the vendor's name or slug
update vendors set is_test = false where id = 'c1150000-0000-4000-8000-0000000000b2';
select t_assert(exists (select 1 from catalog_vendor_cards()
  where vendor_id = 'c1150000-0000-4000-8000-0000000000b2'),
  'clearing the flag puts the vendor back on the customer list');
update vendors set is_test = true where id = 'c1150000-0000-4000-8000-0000000000b2';
select t_assert(not exists (select 1 from search_dishes('tvshakshuka')
  where vendor_id = 'c1150000-0000-4000-8000-0000000000b2'),
  'setting it again takes the dishes back out of search');

rollback;
