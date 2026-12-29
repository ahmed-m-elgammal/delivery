-- 0376, second half: a weighed item cannot be given choices by a live edit.

-- Split out of 376_a_weighed_live_edit.sql to stay under the 350-line cap
-- (AGENTS.md rule 4). Its own fixture prefix (f8375, slug ap375), because the
-- suite is cumulative and the first file's rows are already committed.

begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('f8375000-0000-4000-8000-0000000000a1'),
  ('f8375000-0000-4000-8000-0000000000b1');
insert into users (id, auth_provider) values
  ('f8375000-0000-4000-8000-0000000000a1', 'google'),
  ('f8375000-0000-4000-8000-0000000000b1', 'google');
insert into user_roles (user_id, role, status) values
  ('f8375000-0000-4000-8000-0000000000a1', 'admin', 'approved'),
  ('f8375000-0000-4000-8000-0000000000b1', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f8375b00-0000-4000-8000-000000000001', 'supermarket', 'ap375',
   '{"ar": "سوق", "en": "Market"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f8375b00-0000-4000-8000-000000000001', 'f8375000-0000-4000-8000-0000000000b1');

-- rice, already live and already plain
insert into items (id, vendor_id, name, is_available) values
  ('f8375c00-0000-4000-8000-000000000001', 'f8375b00-0000-4000-8000-000000000001',
   '{"ar": "رز", "en": "Rice"}', true);
insert into item_variants (id, item_id, label, price, is_available) values
  ('f8375d00-0000-4000-8000-000000000001', 'f8375c00-0000-4000-8000-000000000001',
   '{}', 5000, true);

create or replace function t_374_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate;
end $f$;
grant execute on function t_374_err(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub": "f8375000-0000-4000-8000-0000000000a1"}', false);
-- the third door (QA): an item that is ALREADY sold by the kilo, and a live
-- edit that adds a priced option group. Nothing about the weight changes, so
-- a guard that only looks at weight keys never runs - and the shop ends up
-- with extras the resolver will not charge.
reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8375e00-0000-4000-8000-000000000009', 'f8375b00-0000-4000-8000-000000000001',
   'f8375c00-0000-4000-8000-000000000001',
   '{"sold_by_weight": true, "price_per_kg": 4500, "weight_options": [{"grams": 500}]}',
   'f8375000-0000-4000-8000-0000000000b1');
set role authenticated;
select approve_item_edit('f8375e00-0000-4000-8000-000000000009');
reset role;
select t_assert(
  (select sold_by_weight from items where id = 'f8375c00-0000-4000-8000-000000000001'),
  'the item is weighed before the next edit');

insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8375e00-0000-4000-8000-000000000010', 'f8375b00-0000-4000-8000-000000000001',
   'f8375c00-0000-4000-8000-000000000001',
   '{"option_groups": [{"name": {"en": "Extras", "ar": "إضافات"}, "kind": "extra",
                        "min_select": 0, "max_select": 1,
                        "options": [{"name": {"en": "Bag", "ar": "شنطة"}, "price": 500}]}]}',
   'f8375000-0000-4000-8000-0000000000b1');
select t_assert(
  t_374_err($q$set role authenticated;
select approve_item_edit('f8375e00-0000-4000-8000-000000000010')$q$) = '22023',
  'a weighed item cannot be given choices by a live edit either');

select t_assert(
  (select count(*) from item_option_groups
    where item_id = 'f8375c00-0000-4000-8000-000000000001') = 0,
  'and no choices are written');

reset role;
delete from item_edits where id in ('f8375e00-0000-4000-8000-000000000009',
                                    'f8375e00-0000-4000-8000-000000000010');

-- ---------------------------------------------------------------------------
-- 5. a plain price edit still works exactly as it did
-- ---------------------------------------------------------------------------
reset role;
insert into item_edits (id, vendor_id, item_id, proposed, submitted_by) values
  ('f8375e00-0000-4000-8000-000000000007', 'f8375b00-0000-4000-8000-000000000001',
   'f8375c00-0000-4000-8000-000000000001',
   '{"variants": [{"id": "f8375d00-0000-4000-8000-000000000001", "price": 6000}]}',
   'f8375000-0000-4000-8000-0000000000b1');
set role authenticated;
select approve_item_edit('f8375e00-0000-4000-8000-000000000007');

select t_assert(
  (select price from item_variants where id = 'f8375d00-0000-4000-8000-000000000001') = 6000,
  'a plain price edit is unchanged');

rollback;
