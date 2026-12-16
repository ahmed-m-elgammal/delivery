-- 0222: the money hook raises on an outcome it was not taught, instead of
-- reading it as theft.
--
-- 0213 decides "if refused ... else theft". part_outcomes' check constraint
-- admits only those two today, so the else is unreachable - until a third
-- outcome is added and only the constraint is widened. Then a decision that is
-- not theft reverses the rider's cash_collected and debits the food against him,
-- silently. The constraint is dropped here to reach the branch, which is the
-- only way to test a value the table does not yet accept, and it is put back
-- before the file ends.
--
-- The theft branch itself is asserted first: it is the code that moved, and the
-- assertion is that it still reverses the cash and debits the food.
-- Rolls back; ids use fc23.
reset role;
begin;

insert into auth.users (id) values
  ('fc230000-0000-4000-8000-000000000001'),
  ('fc230000-0000-4000-8000-000000000002'),
  ('fc230000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fc230000-0000-4000-8000-000000000001', 'google', true, 'Admin 23', '01000023001', 'a23@test.example'),
  ('fc230000-0000-4000-8000-000000000002', 'google', true, 'Customer 23', '01000023002', 'c23@test.example'),
  ('fc230000-0000-4000-8000-000000000003', 'google', true, 'Rider 23', '01000023003', 'r23@test.example');
insert into user_roles (user_id, role, status) values
  ('fc230000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fc230000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values ('fc230000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fc231000-0000-4000-8000-00000000000a', 'restaurant', 'rf23',
   '{"ar": "أ", "en": "Vendor 23"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fc232000-0000-4000-8000-00000000000a', 'fc231000-0000-4000-8000-00000000000a',
   '{"ar": "فرع", "en": "Branch"}', '{"ar": "شارع", "en": "Street"}', array['01000000003']);
insert into items (id, vendor_id, name, needs_preparation) values
  ('fc233000-0000-4000-8000-00000000000a', 'fc231000-0000-4000-8000-00000000000a',
   '{"en": "Platter"}', true);
insert into orders (id, settings_snapshot, customer_id, items_total, delivery_fee_total,
                    total_payable, address_line, address_phone)
values ('fc235000-0000-4000-8000-00000000000a', '{"commission_pct":20}',
        'fc230000-0000-4000-8000-000000000002', 9000, 2500, 11500, 'Street 1', '01000023002');

create or replace function t_part_23(p_part uuid) returns void
language plpgsql as $f$
begin
  insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, items_total,
                           rider_id, commission_pct, status_code)
  values (p_part, 'fc235000-0000-4000-8000-00000000000a',
          'fc231000-0000-4000-8000-00000000000a',
          'fc232000-0000-4000-8000-00000000000a', 'delivery_platform', 9000,
          'fc230000-0000-4000-8000-000000000003', 20, 'delivered');
  insert into order_items (part_id, item_id, item_name, quantity, unit_price, line_total)
  values (p_part, 'fc233000-0000-4000-8000-00000000000a', '{"en": "Platter"}', 1, 9000, 9000);
  insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount)
  values ('rider', 'fc230000-0000-4000-8000-000000000003',
          'fc235000-0000-4000-8000-00000000000a', p_part, 'cash_collected', 11500);
end $f$;

create or replace function t_o23(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;

select t_part_23('fc234000-0000-4000-8000-00000000000a');
select t_part_23('fc234000-0000-4000-8000-00000000000b');

-- 1. theft still does what 0213 made it do
insert into part_outcomes (part_id, order_id, outcome, reason_code, actor_id,
                           actor_role, food_piasters, payer_food, payer_returnable)
values ('fc234000-0000-4000-8000-00000000000a', 'fc235000-0000-4000-8000-00000000000a',
        'theft', 'theft', 'fc230000-0000-4000-8000-000000000001', 'admin',
        9000, 'rider', 'rider');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc234000-0000-4000-8000-00000000000a'
    and entry_type = 'cash_collected') = 0,
  'theft still reverses the cash the rider never collected');
select t_assert((select amount from ledger_entries
  where part_id = 'fc234000-0000-4000-8000-00000000000a'
    and entry_type = 'adjustment') = 9000,
  'and still debits the food against him');

-- 2. an outcome value nobody has taught the money path: it must raise, and it
-- must leave the rider's cash alone. The constraint is what makes the branch
-- unreachable today, so it comes off for this one insert.
alter table part_outcomes drop constraint part_outcomes_outcome_check;
select t_assert(t_o23($q$insert into part_outcomes
    (part_id, order_id, outcome, reason_code, actor_id, actor_role, food_piasters,
     payer_food, payer_returnable)
  values ('fc234000-0000-4000-8000-00000000000b', 'fc235000-0000-4000-8000-00000000000a',
          'undecided', 'theft', 'fc230000-0000-4000-8000-000000000001', 'admin',
          9000, 'rider', 'rider')$q$) = 'outcome:unknown_outcome',
  'an outcome the money path was not taught raises, rather than reading as theft');
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
  where part_id = 'fc234000-0000-4000-8000-00000000000b'
    and entry_type = 'cash_collected') = 11500,
  'the rider''s cash on that part is untouched: nothing reversed it');
select t_assert(not exists (select 1 from ledger_entries
  where part_id = 'fc234000-0000-4000-8000-00000000000b'
    and entry_type = 'adjustment'),
  'and nothing was debited against him for a decision that was not theft');
select t_assert(not exists (select 1 from part_outcomes
  where part_id = 'fc234000-0000-4000-8000-00000000000b'),
  'the decision itself did not land either');
alter table part_outcomes add constraint part_outcomes_outcome_check
  check (outcome in ('refused', 'theft'));
select t_assert((select count(*) from pg_constraint
  where conrelid = 'part_outcomes'::regclass
    and conname = 'part_outcomes_outcome_check') = 1,
  'the constraint is back for whichever file runs next');
rollback;
