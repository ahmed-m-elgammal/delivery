-- 0367: every rule on a row is checked against every row, so no row can be in
-- the state where an update of it is refused by a rule it never had to meet.
--
-- That state is what locked a customer out: 0086 added the line rule NOT VALID,
-- the rows written before it were never repaired, and any UPDATE of one of them
-- raised 23514 - so the customer could not delete it, could not clear its
-- default, and could not save a new address. NOT VALID is the shape that lets
-- this happen, and nothing in the repo noticed the constraints left behind.
--
-- Two things here. The guard, which is about the whole schema and not only
-- addresses: a constraint that is still NOT VALID after every migration - a
-- check or a foreign key, which is re-checked on every update of the row the
-- same way - is a row somewhere that a rule refuses and a write will trip over. The paths,
-- which are the ones the repair must leave exactly as they were for a customer
-- whose addresses are all fine.

reset role;
begin;

select t_assert(
  (select count(*) from pg_constraint c
     join pg_class t on t.oid = c.conrelid
     join pg_namespace n on n.oid = t.relnamespace
    where n.nspname = 'public' and c.contype in ('c', 'f')
      and not c.convalidated) = 0,
  'no constraint in the schema is left NOT VALID: ' ||
  coalesce((select string_agg(t.relname || '.' || c.conname, ', ')
              from pg_constraint c
              join pg_class t on t.oid = c.conrelid
              join pg_namespace n on n.oid = t.relnamespace
             where n.nspname = 'public' and c.contype in ('c', 'f')
               and not c.convalidated),
           'none'));

-- a customer whose addresses are all fine sees no change at all: the save, the
-- default move and the delete answer exactly as they did before the repair
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values ('c3670000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('c3670000-0000-4000-8000-000000000001', 'google', true);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"c3670000-0000-4000-8000-000000000001"}', false);

select t_assert(
  t_ms($q$select add_address('12 Nile street', '01000003671', 31.04, 31.23)$q$) = 'ok',
  'a valid address still saves');

select t_assert(
  t_ms($q$select add_address('Villa 7', '01000003671', 31.05, 31.24, 'work', true)$q$) = 'ok',
  'a second one still saves and becomes the default');

-- the app's default move: clear, then set
select t_assert(
  t_ms($q$update addresses set is_default = false
          where user_id = 'c3670000-0000-4000-8000-000000000001'
            and is_default and deleted_at is null$q$) = 'ok',
  'the default-clearing step still works');

-- the rule is not weakened by any of this
select t_assert(
  t_ms($q$select add_address('25-', '01000003671', 31.06, 31.25)$q$) = 'add_address:invalid_line',
  'a line with no letter in it is still refused on the way in');

-- and the table refuses it whoever writes, as 0086 says
do $direct$
begin
  insert into addresses (user_id, line, phone, location, is_default)
  values ('c3670000-0000-4000-8000-000000000001', '25-', '01000003672',
          st_geogfromtext('SRID=4326;POINT(31.06 31.25)'), false);
  raise exception 'TEST FAILED: the constraint let a line with no letter in';
exception when check_violation then
  null; -- the constraint did its job
end $direct$;

-- the app's delete, unchanged
select t_assert(
  t_ms($q$update addresses set deleted_at = now(), is_default = false
          where line = 'Villa 7'$q$) = 'ok',
  'a valid address still deletes');

reset role;
rollback;
