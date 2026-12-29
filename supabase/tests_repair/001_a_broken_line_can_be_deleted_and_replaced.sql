-- 0367: a customer whose saved address breaks the line rule can delete it, and
-- can save a new one without doing anything else first.
--
-- The database here is the one supabase/tests_repair/000 leaves behind (a
-- broken row that is a default, a broken row that is all its customer has, a
-- row with nothing wrong, a row with an overlong floor, a live row with no line
-- and no point) after the repair migration has run. Driven by
-- tools/test_address_repair.mjs, which applies 000, the migration, then this.
--
-- The three paths the defect broke, each one the statement the app actually
-- sends (packages/profile/lib/src/data/supabase_address_repository.dart, and
-- add_address in the database):
--
--   delete      update addresses set deleted_at = now(), is_default = false
--                where id = ...
--   setDefault  update addresses set is_default = false
--                where user_id = ... and is_default and deleted_at is null
--   save        select add_address(...), whose own first step is that clear
--
-- Before the repair every one of them raised 23514 on the broken row, so the
-- customer could not delete it, could not replace it, and could not move the
-- default off it.

reset role;

-- run a statement and answer 'ok', or the sqlstate and message it raised, so a
-- refusal is reported as the refusal it is rather than ending the file
create or replace function t_try(p_sql text) returns text
language plpgsql as $$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ': ' || sqlerrm;
end $$;

-- what a row looks like now, so a failed assertion says what it found instead
-- of only what it wanted
create or replace function t_row(p_id uuid) returns text
language sql stable as $$
  select coalesce(
    (select 'deleted_at=' || coalesce(deleted_at::text, 'null')
            || ' line=' || coalesce(quote_literal(line), 'null')
            || ' default=' || is_default
       from addresses where id = p_id),
    'no such row');
$$;

-- ===== the repair itself =====
-- a row with a broken line and a usable point keeps the address and loses only
-- the line: 0175 already allows a live address with a point and no line, and
-- the point is where the rider actually goes
select t_assert(
  (select count(*) from addresses
    where id = 'ad000000-0000-4000-8000-0000000000a1'
      and deleted_at is null and line is null
      and is_default and location is not null) = 1,
  'the broken default keeps the address and its point, and only the line goes, but ' ||
  t_row('ad000000-0000-4000-8000-0000000000a1'));

-- the customer keeps both addresses, and the one that was the default still is
select t_assert(
  (select count(*) from addresses
    where user_id = 'ad000000-0000-4000-8000-00000000000a'
      and deleted_at is null) = 2
  and (select line from addresses where id = 'ad000000-0000-4000-8000-0000000000a2') = '12 Nile street'
  and not (select is_default from addresses where id = 'ad000000-0000-4000-8000-0000000000a2'),
  'the good address is untouched and the default did not move');

-- a row with a broken line and no point at all has nothing left to be an
-- address with, so it stops being one
select t_assert(
  (select count(*) from addresses
    where id = 'ad000000-0000-4000-8000-00000000009b'
      and deleted_at is not null and line is null) = 1,
  'a broken row with no point stops being a live address, but ' ||
  t_row('ad000000-0000-4000-8000-00000000009b'));

select t_assert(
  (select count(*) from addresses
    where user_id = 'ad000000-0000-4000-8000-00000000009a'
      and deleted_at is null) = 0,
  'that customer has no live address left, and a clean slate');

-- a real address that is only too long is cut to the cap, not treated as a
-- line that is not an address: every word of it is real
select t_assert(
  (select line = left(btrim('Villa 7, ' || repeat('12 Nile street, ', 13)), 200)
          and deleted_at is null and is_default and location is not null
     from addresses where id = 'ad000000-0000-4000-8000-0000000000c6'),
  'a line that is only too long is cut to 200 and the address stays live, but ' ||
  t_row('ad000000-0000-4000-8000-0000000000c6'));

select t_assert(
  (select line = left(btrim(repeat('7 El Nasr street, ', 13)), 200)
          and deleted_at is null and is_default
     from addresses where id = 'ad000000-0000-4000-8000-0000000000d6'),
  'a too-long line with no point is cut and the address stays live, but ' ||
  t_row('ad000000-0000-4000-8000-0000000000d6'));

-- the customer whose only address was broken keeps it: the point is still the
-- pin the rider goes to, so nothing has to be retyped or re-pinned
select t_assert(
  (select count(*) from addresses
    where user_id = 'ad000000-0000-4000-8000-00000000000b'
      and deleted_at is null and line is null and location is not null) = 1,
  'the customer whose only address was broken keeps it as a point with no line, but ' ||
  t_row('ad000000-0000-4000-8000-0000000000b1'));

-- a row the migration rewrote says so: addresses_updated_at (0002) sets
-- updated_at on every update, so a repaired row does not still claim it was
-- last touched when it was created
select t_assert(
  (select updated_at > created_at from addresses
    where id = 'ad000000-0000-4000-8000-0000000000a1'),
  'a repaired row carries the time it was repaired');

-- nothing wrong with this one, so nothing touched: not the line, not the
-- default, not the timestamp
select t_assert(
  (select line = 'Villa 7' and is_default and deleted_at is null
          and updated_at = created_at
     from addresses where id = 'ad000000-0000-4000-8000-0000000000c1'),
  'a valid address comes out of the migration untouched');

-- an overlong detail is shortened rather than costing the customer the address
select t_assert(
  (select floor = repeat('f', 20) and deleted_at is null and is_default
     from addresses where id = 'ad000000-0000-4000-8000-0000000000d1'),
  'an overlong floor is cut to the cap and the address stays live');

-- live with neither line nor point: nothing on it says where to go
select t_assert(
  (select deleted_at is not null from addresses where id = 'ad000000-0000-4000-8000-0000000000e1'),
  'a live row with no line and no point stops being a live address');

-- a row that was already deleted keeps its tombstone, loses the line and the
-- detail it should never have held, so the rules can be checked against it too
select t_assert(
  (select line is null and length(note) = 200 and deleted_at is not null
     from addresses where id = 'ad000000-0000-4000-8000-0000000000f1'),
  'a deleted row loses the line and the overlong detail, and stays a row, but ' ||
  t_row('ad000000-0000-4000-8000-0000000000f1'));

-- ===== the rules are enforced for every row from here on =====
select t_assert(
  (select count(*) from pg_constraint
    where conrelid = 'public.addresses'::regclass
      and contype = 'c' and not convalidated) = 0,
  'every check constraint on addresses is validated, so no row can hide from it again');

-- the rule itself is not weakened: the same line is still refused on the way in
select t_assert(
  (select count(*) from addresses
    where line is not null
      and (length(btrim(line)) not between 1 and 200
           or regexp_replace(btrim(line),
                '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
                '', 'g') = '')) = 0,
  'no row in the table holds a line the rule refuses any more');

-- ===== the three paths, on the repaired rows =====
grant select, insert, update, delete on all tables in schema public to authenticated;
grant execute on function t_try(text) to authenticated;
grant execute on function t_assert(boolean, text) to authenticated;

-- 1. delete the row that was broken (the app's soft delete, unchanged)
select t_assert(
  t_try($q$update addresses
           set deleted_at = now(), is_default = false
         where id = 'ad000000-0000-4000-8000-0000000000a1'$q$) = 'ok',
  'the row that was broken can be deleted');

-- 2. the default-clearing step, on the address that is the default now
select t_assert(
  t_try($q$update addresses set is_default = false
          where user_id = 'ad000000-0000-4000-8000-00000000000a'
            and is_default and deleted_at is null$q$) = 'ok',
  'the default-clearing step works on the repaired set');
update addresses set is_default = true
 where id = 'ad000000-0000-4000-8000-0000000000a2';

-- 3. save a new address, which clears the default first: the customer whose
--    only address was broken can order again, and add a line without losing the
--    pin they already had
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"ad000000-0000-4000-8000-00000000000b"}', false);
select t_assert(
  t_try($q$select add_address('5 Makram Ebeid', '01000000002', 30.05, 31.34)$q$) = 'ok',
  'a customer whose only address was broken can save a new one');

select t_assert(
  (select count(*) from addresses
    where user_id = 'ad000000-0000-4000-8000-00000000000b'
      and deleted_at is null and is_default and line = '5 Makram Ebeid') = 1,
  'the new address is the customer''s default, and the point-only one gave the flag up');

-- and the rule still refuses what it refused: the repair did not open the door
do $refused$
declare
  v_answer text := t_try($q$select add_address('25-', '01000000002', 30.05, 31.34)$q$);
begin
  if v_answer <> 'P0001: add_address:invalid_line' then
    raise exception 'TEST FAILED: a line with no letter in it answered %', v_answer;
  end if;
end $refused$;

reset role;

-- 4. a normal save and a normal delete, for a customer with nothing wrong
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"ad000000-0000-4000-8000-00000000000c"}', false);
select t_assert(
  t_try($q$select add_address('9 El Nasr street', '01000000003', 30.06, 31.35, 'work', true)$q$) = 'ok',
  'a customer with only valid addresses saves a new one exactly as before');
reset role;

select t_assert(
  t_try($q$update addresses set deleted_at = now(), is_default = false
         where id = 'ad000000-0000-4000-8000-0000000000c1'$q$) = 'ok',
  'and deletes one exactly as before');

-- ===== the class is gone: every row in the table can be updated =====
-- the defect was never one row's content, it was a row no update could touch.
-- This walks the table and updates each row, so a new rule that arrives NOT
-- VALID over rows that break it fails here instead of in a customer's hands.
do $sweep$
declare
  r record;
begin
  for r in select id from addresses loop
    begin
      update addresses set label = label where id = r.id;
    exception when others then
      raise exception 'TEST FAILED: address % cannot be updated: % (%)',
        r.id, sqlerrm, sqlstate;
    end;
  end loop;
end $sweep$;
