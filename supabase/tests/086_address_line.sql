-- 0086: an address line has to look like an address.
-- Runs as the authenticated role. Rolls back.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('8f000000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('8f000000-0000-4000-8000-000000000001', 'google', true);

create or replace function t_al(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_al(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"8f000000-0000-4000-8000-000000000001"}', false);

-- refused: nothing a rider can act on
select t_assert(t_al($q$select add_address('25-', '01000000001', 31.04, 31.23)$q$) = 'add_address:invalid_line',
  'a line of digits and a dash is refused');
select t_assert(t_al($q$select add_address('12345', '01000000001', 31.04, 31.23)$q$) = 'add_address:invalid_line',
  'digits alone are refused');
select t_assert(t_al($q$select add_address('-----', '01000000001', 31.04, 31.23)$q$) = 'add_address:invalid_line',
  'punctuation alone is refused');
-- the case that decides the rule's shape: [[:digit:]] is ASCII only, so a
-- strip built on it alone would let Arabic-Indic digits through
select t_assert(t_al($q$select add_address('٢٥', '01000000001', 31.04, 31.23)$q$) = 'add_address:invalid_line',
  'Arabic-Indic digits alone are refused');
select t_assert(t_al($q$select add_address('۲۵', '01000000001', 31.04, 31.23)$q$) = 'add_address:invalid_line',
  'Eastern Arabic-Indic digits alone are refused');
select t_assert(t_al($q$select add_address('', '01000000001', 31.04, 31.23)$q$) = 'add_address:invalid_line',
  'an empty line is refused');
select t_assert(t_al($q$select add_address('   ', '01000000001', 31.04, 31.23)$q$) = 'add_address:invalid_line',
  'a line of spaces is refused');
select t_assert(t_al($q$select add_address(null, '01000000001', 31.04, 31.23)$q$) = 'add_address:invalid_line',
  'a null line is refused');
select t_assert(t_al(format($q$select add_address(%L, '01000000001', 31.04, 31.23)$q$, repeat('x', 201))) = 'add_address:invalid_line',
  'a 201 character line is refused');

-- accepted: short, real, and the reason the rule is a letter count rather
-- than a length
create temp table made_line (id uuid, sent text);
grant all on made_line to authenticated;

insert into made_line select add_address('ش 9', '01000000001', 31.04, 31.23), 'ش 9';
select t_assert((select line from addresses where id = (select id from made_line)) = 'ش 9',
  'a one letter Arabic address is kept');

truncate made_line;
insert into made_line select add_address('بيت 4', '01000000001', 31.04, 31.23), 'بيت 4';
select t_assert((select line from addresses where id = (select id from made_line)) = 'بيت 4',
  'a short Arabic address is kept');

truncate made_line;
insert into made_line select add_address('ش ٢٥', '01000000001', 31.04, 31.23), 'ش ٢٥';
select t_assert((select line from addresses where id = (select id from made_line)) = 'ش ٢٥',
  'a one letter address with Arabic-Indic digits is kept');

truncate made_line;
insert into made_line select add_address('Villa 7', '01000000001', 31.04, 31.23), 'Villa 7';
select t_assert((select line from addresses where id = (select id from made_line)) = 'Villa 7',
  'a short Latin address is kept');

-- the table refuses it too, whoever writes: the policy on addresses is
-- `for all` on the owner, so a customer can insert their own row without
-- going through add_address at all
do $direct$
begin
  insert into addresses (user_id, line, phone, location, is_default)
  select user_id, '25-', '01000000002', location, false
    from addresses
   where user_id = '8f000000-0000-4000-8000-000000000001'
   limit 1;
  raise exception 'the constraint let a line with no letter in';
exception when check_violation then
  null; -- the constraint did its job
end $direct$;

do $direct_digits$
begin
  insert into addresses (user_id, line, phone, location, is_default)
  select user_id, '٢٥', '01000000002', location, false
    from addresses
   where user_id = '8f000000-0000-4000-8000-000000000001'
   limit 1;
  raise exception 'the constraint let Arabic-Indic digits in';
exception when check_violation then
  null; -- the constraint did its job
end $direct_digits$;

-- and a well formed row still goes in that way
insert into addresses (user_id, line, phone, location, is_default)
select user_id, '12 Nile street', '01000000003', location, false
  from addresses
 where user_id = '8f000000-0000-4000-8000-000000000001'
 limit 1;
select t_assert(
  (select count(*) from addresses
    where user_id = '8f000000-0000-4000-8000-000000000001' and line = '12 Nile street') = 1,
  'a line with letters is accepted on the direct write');

-- erasure still works: delete_my_account (0075) erases the line by setting it
-- to null, so the constraint has to let a null through. The function layer is
-- what refuses a null line on the way in, tested above.
update addresses set line = null
 where user_id = '8f000000-0000-4000-8000-000000000001' and line = '12 Nile street';
select t_assert(
  (select count(*) from addresses
    where user_id = '8f000000-0000-4000-8000-000000000001' and line is null) = 1,
  'an erased line is still allowed through the constraint');

rollback;
