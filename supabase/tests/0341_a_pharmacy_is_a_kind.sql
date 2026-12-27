-- 0341: the pharmacy kind exists as a row, with both names, and a shop can be
-- filed under it. What the kind may sell is a product rule (AGENTS.md rule 6)
-- and not something this table can hold, so nothing here asserts a shelf.
select t_assert(exists (select 1 from vendor_types where code = 'pharmacy'),
  'the pharmacy kind is seeded');
select t_assert((select name ->> 'en' from vendor_types where code = 'pharmacy') = 'Pharmacy',
  'the pharmacy kind reads Pharmacy in English');
select t_assert((select name ->> 'ar' from vendor_types where code = 'pharmacy') = 'صيدلية',
  'the pharmacy kind reads صيدلية in Arabic');
select t_assert((select is_active from vendor_types where code = 'pharmacy'),
  'the pharmacy kind is active, so the console picker offers it');

-- the card's place on home: next to restaurants and market, which is where Ali
-- asked for it, with supermarket and store folded into the market card so their
-- numbers only keep the table tidy
select t_assert((select sort_order from vendor_types where code = 'pharmacy') = 3,
  'the pharmacy kind sorts at 3');
select t_assert((select sort_order from vendor_types where code = 'market')
                < (select sort_order from vendor_types where code = 'pharmacy'),
  'the pharmacy card sits after the market card');
select t_assert((select sort_order from vendor_types where code = 'pharmacy')
                < (select sort_order from vendor_types where code = 'supermarket'),
  'and before the supermarket code the market card folds in');

-- the defect this file was rewritten for: 5 was already held by a
-- hand-inserted home_kitchen row, and two kinds on one number come back in
-- whichever order Postgres likes. A tie on any active kind fails here.
select t_assert(not exists (
    select 1 from vendor_types where is_active
     group by sort_order having count(*) > 1
  ), 'no two active kinds share a sort order');

-- a shop can carry the kind: the column is a plain reference to this table, and
-- a vendor row on it is what the console creates
insert into vendors (id, type_code, slug, name)
values ('f0341000-0000-4000-8000-000000000001', 'pharmacy', 't341-pharmacy',
        '{"ar": "صيدلية الاختبار", "en": "T341 Pharmacy"}');
select t_assert((select type_code from vendors where slug = 't341-pharmacy') = 'pharmacy',
  'a vendor row can carry the pharmacy kind, and reads back as one');
delete from vendors where slug = 't341-pharmacy';

-- and the table is what makes the kind real rather than the code in the app: a
-- code it does not hold is refused by the foreign key, so an insert is the only
-- way a kind can appear. The refusal is a foreign key violation, not the P0001
-- a guard raises, so t_ms cannot read it and the block catches it instead.
do $do$ begin
  begin
    insert into vendors (type_code, slug, name)
    values ('not_a_type', 't341-nope', '{"ar": "x", "en": "x"}');
    raise exception 'TEST FAILED: a kind that is not in vendor_types was accepted';
  exception when foreign_key_violation then
    null;
  end;
end $do$;
