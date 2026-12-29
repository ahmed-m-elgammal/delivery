-- 0367: the address rows the line rule cannot touch are repaired, and the rules
-- are validated, so no row can hide from them again.
--
-- The defect, proved on the test project. 0086 added
-- addresses_line_is_an_address NOT VALID: the constraint binds every new and
-- updated row and grandfathers the rows written before it, which were never
-- repaired. A row that holds '25-' is therefore in a state where any UPDATE of
-- it - whatever the update is for - is refused with 23514, and three paths
-- touch such a row:
--
--   * add_address clears the old default before it inserts (0175:163-168), so
--     the save aborts before the INSERT and the customer cannot save anything;
--   * the app's delete is a soft delete, one UPDATE of deleted_at and
--     is_default on that row, so the customer cannot remove it either
--     (packages/profile/lib/src/data/supabase_address_repository.dart);
--   * making another address the default is that same clear step, and so is
--     delete_my_account erasing the line (0173:26-33), so both fail too.
--
-- Nothing in the app reads a line on the way out and nothing in the admin
-- console reads or writes a customer's addresses, so the customer was simply
-- locked out of ordering with no way to fix it themselves and no way for
-- support to help.
--
-- What this migration does, in order: it says what it would touch, it takes the
-- three rules 0086, 0156 and 0175 added NOT VALID off, it repairs every row, it
-- puts the rules back on validated against every row, and it says what it did.
-- Every statement is a no-op on a database with nothing to repair, so a second
-- run changes nothing.
--
-- Why the rules come off first. Every UPDATE is checked against every rule, so
-- a row that breaks two of them can be repaired for neither: a row holding both
-- '25-' and an overlong note is refused whichever of the two an update fixes,
-- because the other is still there in the row it writes. Repairing under the
-- rules therefore means one statement per combination, which is the same bug
-- with more places to forget. Taking the rules off, repairing, and putting them
-- back on validated is one path for every combination, and the re-add is itself
-- the proof: a constraint that is not NOT VALID refuses to be created while one
-- row breaks it. The table is locked for writes while they are off (the drop
-- holds ACCESS EXCLUSIVE until the migration commits), so nothing can arrive in
-- between.
--
-- What it does not do: it does not weaken any rule. The three checks are
-- re-created with the same predicates 0086, 0156 and 0175 wrote. It does not
-- delete an address row: orders.address_id points at these rows and the order
-- keeps its own copy of the line (0156), so a row is kept and marked deleted,
-- which is what the app's own delete does. And it does not invent an address
-- line for anybody: a line that is not an address is not repaired into one,
-- because there is nothing to repair it from.
--
-- The repair rule, per row. The point decides, because the point is what a
-- rider navigates to and 0175 already allows a live address with a point and no
-- line:
--   * a line that is only too long, and still has a letter inside the cap, is
--     cut to the cap: every word of it is real, and its length was the only
--     thing wrong with it. A 201-character street is not '25-';
--   * a live row whose line the rule refuses, with a usable point, keeps the
--     address: only the line is erased. The customer keeps the pin, the phone,
--     the floor, the landmark and the default, and has to retype nothing;
--   * the same row with no point either has nothing left that says where to go,
--     so it stops being a live address: the row is kept (orders point at it),
--     its line is erased and its default flag is cleared. The customer can then
--     save a new address, which is the whole point of the migration;
--   * an already-deleted row that still holds such a line keeps the row and
--     loses the line, so the rule holds over every row;
--   * a live row with neither line nor point goes the same way as the first:
--     nothing on it says where to go;
--   * a floor, flat, landmark or note over its cap is cut to the cap rather
--     than costing the customer the address;
--   * a customer left with live addresses and no default gets the newest one as
--     their default, so checkout still has somewhere to go.
--
-- The class, not the row. Repairing the rows would fix this customer and leave
-- the trap open for the next rule somebody adds NOT VALID. Validating the
-- constraints is what closes it: after this migration every row in the table
-- meets every rule, so no update can be refused by a rule the row never had to
-- meet, and a later migration that adds a rule to existing rows has to repair
-- them to add it. supabase/tests/367 asserts that no check constraint in the
-- schema is left NOT VALID, and supabase/tests_repair walks the table updating
-- every row.

-- ===== a rule this migration does not know =====
-- Both projects could carry a check constraint on addresses added by hand or by
-- another branch. This migration repairs the three it knows and validates them;
-- any other rule left NOT VALID would keep its own trap, and nothing here would
-- say so - the report would read clean while a customer stayed locked out. Stop
-- instead and name it, so the next one of these is caught by the database
-- rather than by a customer.
do $$
declare
  v_unknown text;
begin
  select string_agg(conname, ', ' order by conname) into v_unknown
    from pg_constraint
   where conrelid = 'public.addresses'::regclass
     and contype = 'c'
     and not convalidated
     and conname not in ('addresses_line_is_an_address',
                         'addresses_details_are_short',
                         'addresses_line_when_live');
  if v_unknown is not null then
    raise exception '0367: addresses carries a check constraint this migration does not know, and leaving it NOT VALID would keep the same trap for it: %', v_unknown;
  end if;
end $$;

-- ===== what this would touch =====
do $$
declare
  v_live_bad int;
  v_dead_bad int;
  v_no_where int;
  v_long     int;
  v_details  int;
  v_no_default int;
begin
  select count(*) into v_live_bad from addresses
   where deleted_at is null and line is not null
     and (length(btrim(line)) not between 1 and 200
          or regexp_replace(btrim(line),
               '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
               '', 'g') = '');
  select count(*) into v_dead_bad from addresses
   where deleted_at is not null and line is not null
     and (length(btrim(line)) not between 1 and 200
          or regexp_replace(btrim(line),
               '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
               '', 'g') = '');
  select count(*) into v_no_where from addresses
   where deleted_at is null and line is null and location is null;
  select count(*) into v_long from addresses
   where line is not null and length(btrim(line)) > 200
     and regexp_replace(left(btrim(line), 200),
          '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
          '', 'g') <> '';
  select count(*) into v_details from addresses
   where (floor is not null and length(btrim(floor)) not between 1 and 20)
      or (apartment is not null and length(btrim(apartment)) not between 1 and 20)
      or (landmark is not null and length(btrim(landmark)) not between 1 and 120)
      or (note is not null and length(btrim(note)) not between 1 and 200);
  select count(*) into v_no_default from addresses a
   where a.deleted_at is null
     and not exists (select 1 from addresses d
                      where d.user_id = a.user_id and d.deleted_at is null and d.is_default);
  raise notice '0367: % row(s) hold a real address that is only too long and is cut to 200, % live address row(s) hold a line the rule refuses (those with a point keep the address and lose the line, those without stop being live), % deleted row(s) still hold one and lose it, % live row(s) have neither line nor point, % row(s) hold a detail over its cap, % live row(s) are in a set with no default',
    v_long, v_live_bad, v_dead_bad, v_no_where, v_details, v_no_default;
end $$;

-- ===== the rules off =====
alter table addresses drop constraint if exists addresses_line_is_an_address;
alter table addresses drop constraint if exists addresses_details_are_short;
alter table addresses drop constraint if exists addresses_line_when_live;

-- ===== the repair =====

-- a line that is only too long is still a real address. Cut it to the cap
-- rather than call it a line with no address in it, and cut it wherever the cut
-- still leaves a letter - a line whose only letter sits past the cap has
-- nothing to cut down to, and the passes below deal with it. This runs before
-- them, so a long line is never erased or deleted for its length.
update addresses
   set line = left(btrim(line), 200)
 where line is not null
   and length(btrim(line)) > 200
   and regexp_replace(left(btrim(line), 200),
        '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
        '', 'g') <> '';

-- a live row whose line is not an address, and which still has a point: the
-- point is where the rider goes, so the address is kept and only the line goes.
-- Nothing is retyped and nothing is re-pinned.
with bad as (
  select id from addresses
   where deleted_at is null and line is not null
     and (length(btrim(line)) not between 1 and 200
          or regexp_replace(btrim(line),
               '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
               '', 'g') = '')
)
update addresses a
   set line = null
  from bad
 where a.id = bad.id
   and a.location is not null;

-- the same row with no point either: the line was the only thing that said
-- where to go, and it is not an address, so there is nothing left to deliver
-- to. Kept (orders point at it), line erased, default cleared.
with bad as (
  select id from addresses
   where deleted_at is null and line is not null
     and (length(btrim(line)) not between 1 and 200
          or regexp_replace(btrim(line),
               '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
               '', 'g') = '')
)
update addresses a
   set deleted_at = now(),
       is_default = false,
       line = null
  from bad
 where a.id = bad.id
   and a.location is null;

-- an already-deleted row that still holds one: the line goes, the row stays
with bad as (
  select id from addresses
   where deleted_at is not null and line is not null
     and (length(btrim(line)) not between 1 and 200
          or regexp_replace(btrim(line),
               '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
               '', 'g') = '')
)
update addresses a
   set line = null
  from bad
 where a.id = bad.id;

-- live with nothing that says where to go
update addresses
   set deleted_at = now(),
       is_default = false
 where deleted_at is null and line is null and location is null;

-- a detail over its cap is cut, not a reason to lose the address. An empty one
-- after trimming is no detail at all.
update addresses
   set floor = case when btrim(floor) = '' then null else left(btrim(floor), 20) end,
       apartment = case when btrim(apartment) = '' then null else left(btrim(apartment), 20) end,
       landmark = case when btrim(landmark) = '' then null else left(btrim(landmark), 120) end,
       note = case when btrim(note) = '' then null else left(btrim(note), 200) end
 where (floor is not null and length(btrim(floor)) not between 1 and 20)
    or (apartment is not null and length(btrim(apartment)) not between 1 and 20)
    or (landmark is not null and length(btrim(landmark)) not between 1 and 120)
    or (note is not null and length(btrim(note)) not between 1 and 200);

-- a customer whose default was one of the rows above gets the newest address
-- they have left, which is the rule the app's own delete follows
update addresses a
   set is_default = true
 where a.deleted_at is null
   and a.id = (select x.id from addresses x
                where x.user_id = a.user_id and x.deleted_at is null
                order by x.created_at desc, x.id
                limit 1)
   and not exists (select 1 from addresses d
                    where d.user_id = a.user_id and d.deleted_at is null and d.is_default);

-- ===== the rules back on, validated =====
-- The same three predicates 0086, 0156 and 0175 wrote, without NOT VALID: the
-- add scans every row and refuses if one still breaks it, which is the proof
-- that nothing was missed. NOT VALID was the shape that let the trap exist.
alter table addresses
  add constraint addresses_line_is_an_address
  check (
    line is null
    or (
      length(btrim(line)) between 1 and 200
      -- a letter of any script survives the strip; digits of every set an
      -- Arabic address could hold, punctuation and spaces do not
      and regexp_replace(btrim(line),
            '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
            '', 'g') <> ''
    )
  );

alter table addresses
  add constraint addresses_details_are_short check (
    (floor is null or length(btrim(floor)) between 1 and 20)
    and (apartment is null or length(btrim(apartment)) between 1 and 20)
    and (landmark is null or length(btrim(landmark)) between 1 and 120)
    and (note is null or length(btrim(note)) between 1 and 200)
  );

alter table addresses
  add constraint addresses_line_when_live
  check (deleted_at is not null or line is not null or location is not null);

do $$
begin
  raise notice '0367: every address row meets every rule, and the three rules are validated';
end $$;
