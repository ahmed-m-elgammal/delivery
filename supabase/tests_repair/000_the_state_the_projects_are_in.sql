-- The state both projects are in, built on purpose: the line rule is present
-- and NOT VALID, and the table holds rows it refuses.
--
-- 0086 added addresses_line_is_an_address NOT VALID, so the rows written before
-- it were never repaired: the constraint binds every new and updated row and
-- grandfathers the old ones forever. This file puts a scratch database back in
-- that state - the three rules 0086, 0156 and 0175 added are dropped, the rows
-- they refuse are written, and the rules go back on NOT VALID, which is exactly
-- what the projects hold today.
--
-- The rows, one per way a row can be in that state:
--
--   A  a broken line that is the default, beside a good address
--   B  a broken line and nothing else - the customer's only address
--   C  nothing wrong at all: the control that must come out untouched
--   D  a good line with a floor over the 20 characters 0156 allows
--   E  live with no line and no point, which 0175 refuses
--   F  already deleted, and still holding a line and a note the rules refuse
--   G  a broken line and no point at all, which is nothing left to deliver to
--   H  a real address that is only too long, with a point
--   I  a real address that is only too long, with no point
--
-- Run by tools/test_address_repair.mjs, which applies this, then the repair
-- migration, then 001. Never part of supabase/tests: the suite runs after every
-- migration, where no row can be in this state any more.

reset role;

alter table addresses drop constraint if exists addresses_line_is_an_address;
alter table addresses drop constraint if exists addresses_details_are_short;
alter table addresses drop constraint if exists addresses_line_when_live;

insert into auth.users (id) values
  ('ad000000-0000-4000-8000-00000000000a'),
  ('ad000000-0000-4000-8000-00000000000b'),
  ('ad000000-0000-4000-8000-00000000000c'),
  ('ad000000-0000-4000-8000-00000000000d'),
  ('ad000000-0000-4000-8000-00000000000e'),
  ('ad000000-0000-4000-8000-00000000000f'),
  ('ad000000-0000-4000-8000-00000000009a'),
  ('ad000000-0000-4000-8000-0000000000c5'),
  ('ad000000-0000-4000-8000-0000000000d5');
insert into users (id, auth_provider, profile_complete) values
  ('ad000000-0000-4000-8000-00000000000a', 'google', true),
  ('ad000000-0000-4000-8000-00000000000b', 'google', true),
  ('ad000000-0000-4000-8000-00000000000c', 'google', true),
  ('ad000000-0000-4000-8000-00000000000d', 'google', true),
  ('ad000000-0000-4000-8000-00000000000e', 'google', true),
  ('ad000000-0000-4000-8000-00000000000f', 'google', true),
  ('ad000000-0000-4000-8000-00000000009a', 'google', true),
  ('ad000000-0000-4000-8000-0000000000c5', 'google', true),
  ('ad000000-0000-4000-8000-0000000000d5', 'google', true);

-- A: the row this whole migration is about - line '25-' is the one Ali's own
-- account holds, and it is the default, so every path that clears a default
-- touches it
insert into addresses (id, user_id, label, line, phone, location, is_default) values
  ('ad000000-0000-4000-8000-0000000000a1', 'ad000000-0000-4000-8000-00000000000a',
   'home', '25-', '01000000001',
   st_geogfromtext('SRID=4326;POINT(31.04 31.23)'), true),
  ('ad000000-0000-4000-8000-0000000000a2', 'ad000000-0000-4000-8000-00000000000a',
   'work', '12 Nile street', '01000000001',
   st_geogfromtext('SRID=4326;POINT(31.05 31.24)'), false),
-- B: the same broken line, and it is all this customer has
  ('ad000000-0000-4000-8000-0000000000b1', 'ad000000-0000-4000-8000-00000000000b',
   'home', '25-', '01000000002',
   st_geogfromtext('SRID=4326;POINT(31.06 31.25)'), true),
-- C: nothing to repair
  ('ad000000-0000-4000-8000-0000000000c1', 'ad000000-0000-4000-8000-00000000000c',
   'home', 'Villa 7', '01000000003',
   st_geogfromtext('SRID=4326;POINT(31.07 31.26)'), true),
-- E: live, and nothing on it says where to go
  ('ad000000-0000-4000-8000-0000000000e1', 'ad000000-0000-4000-8000-00000000000e',
   'home', null, '01000000005', null, true);

-- D: the line is fine, only the floor breaks 0156's cap
insert into addresses (id, user_id, label, line, phone, location, is_default, floor)
values
  ('ad000000-0000-4000-8000-0000000000d1', 'ad000000-0000-4000-8000-00000000000d',
   'home', 'Villa 9', '01000000004',
   st_geogfromtext('SRID=4326;POINT(31.08 31.27)'), true, repeat('f', 30));

-- F: deleted already, and the delete could not have been the app's - that
-- update is one of the ones the constraint refuses - so it is a row from before
-- 0086 that something else marked. It still breaks two rules.
insert into addresses (id, user_id, label, line, phone, location, is_default,
                       deleted_at, note)
values
  ('ad000000-0000-4000-8000-0000000000f1', 'ad000000-0000-4000-8000-00000000000f',
   'home', '25-', '01000000006',
   st_geogfromtext('SRID=4326;POINT(31.09 31.28)'), false, now(), repeat('n', 250));

-- G: the same broken line, and no point either, so once the line is gone there
-- is nothing on the row that says where to go
insert into addresses (id, user_id, label, line, phone, location, is_default)
values
  ('ad000000-0000-4000-8000-00000000009b', 'ad000000-0000-4000-8000-00000000009a',
   'home', '25-', '01000000007', null, true);

-- H and I: the same street address, written out past the 200 characters the
-- rule allows. Every word of it is real, so the only thing wrong is the length.
insert into addresses (id, user_id, label, line, phone, location, is_default)
values
  ('ad000000-0000-4000-8000-0000000000c6', 'ad000000-0000-4000-8000-0000000000c5',
   'home', 'Villa 7, ' || repeat('12 Nile street, ', 13), '01000000008',
   st_geogfromtext('SRID=4326;POINT(31.10 31.29)'), true),
  ('ad000000-0000-4000-8000-0000000000d6', 'ad000000-0000-4000-8000-0000000000d5',
   'home', repeat('7 El Nasr street, ', 13), '01000000009', null, true);

-- the rules go back on exactly as 0086, 0156 and 0175 left them: NOT VALID, so
-- they bind the next write and grandfather these rows
alter table addresses
  add constraint addresses_line_is_an_address
  check (
    line is null
    or (
      length(btrim(line)) between 1 and 200
      and regexp_replace(btrim(line),
            '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
            '', 'g') <> ''
    )
  ) not valid;

alter table addresses
  add constraint addresses_details_are_short check (
    (floor is null or length(btrim(floor)) between 1 and 20)
    and (apartment is null or length(btrim(apartment)) between 1 and 20)
    and (landmark is null or length(btrim(landmark)) between 1 and 120)
    and (note is null or length(btrim(note)) between 1 and 200)
  ) not valid;

alter table addresses
  add constraint addresses_line_when_live
  check (deleted_at is not null or line is not null or location is not null)
  not valid;
