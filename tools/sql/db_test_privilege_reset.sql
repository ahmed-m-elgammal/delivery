-- Put every role's grants on the objects the migrations created back to the
-- snapshot taken before the first test file ran
-- (tools/sql/db_test_privilege_snapshot.sql). The runner emits this after every
-- file, so a grant in one file is not visible to the next file's privilege
-- assertions, and the API-role guard that runs last reads the state the
-- migrations leave.
--
-- The rule, and the reason this file is not a blanket restore: an object that
-- existed when the snapshot was taken is the migrations' surface, and the reset
-- owns its privileges. An object a test file creates - a helper like t_bh, a
-- temp table, a function the file makes for itself - is not in the snapshot, so
-- the reset leaves it and its grants completely alone. That is deliberate:
-- create or replace keeps a function's ACL, and a file that creates a helper
-- and grants it to authenticated expects the next file to still be able to call
-- it. Revoking a grant on an object with no baseline would be the reset
-- inventing a rule for something it never recorded.
--
-- It moves only what differs from the snapshot: grants a file added are
-- revoked, grants a file removed are handed back. Nothing else is touched, so a
-- file that grants what it needs keeps working, and a file that leans on a
-- wider grant than the migrations give it now fails on its own line instead of
-- passing on a neighbour's leftovers.
--
-- The verify block at the end is the part that makes a green mean something: if
-- any difference on a migration object is still there after the two loops - a
-- role this session cannot alter, a privilege that needs ownership - the suite
-- stops with the role, the object and the privilege named, instead of leaking
-- it forward.
--
-- reset role first: a file that ends while still set to authenticated would
-- otherwise make every statement below run as that role, where revoking its
-- own grants is not allowed.
reset role;

-- The drift between the snapshot and now, on migration objects only. or
-- replace: the runner emits this whole file after every file, so it runs 80
-- times in one session and the helper must be re-creatable.
create or replace function pg_temp.db_test_priv_drift()
returns table (direction text, role_name text, rel text, kind text, priv text,
               col text)
language sql stable as $fn$
  with base as (select * from pg_temp.db_test_priv_baseline),
       cur as (select * from pg_temp.db_test_current_privs()),
       ours as (select distinct kind, rel from base)
  select 'extra', c.role_name, c.rel, c.kind, c.priv, c.col
    from cur c
    join ours o on o.kind = c.kind and o.rel = c.rel
   where not exists (select 1 from base b
                      where b.kind = c.kind and b.rel = c.rel
                        and b.role_name = c.role_name and b.priv = c.priv
                        and b.col is not distinct from c.col)
  union all
  select 'missing', b.role_name, b.rel, b.kind, b.priv, b.col
    from base b
   where not exists (select 1 from cur c
                      where c.kind = b.kind and c.rel = b.rel
                        and c.role_name = b.role_name and c.priv = b.priv
                        and c.col is not distinct from b.col)
$fn$;

do $reset$
declare
  r record;
begin
  for r in select * from pg_temp.db_test_priv_drift() where direction = 'extra'
  loop
    execute pg_temp.db_test_priv_sql('revoke', r.role_name, r.kind, r.rel,
                                     r.priv, r.col);
  end loop;

  for r in select * from pg_temp.db_test_priv_drift() where direction = 'missing'
  loop
    execute pg_temp.db_test_priv_sql('grant', r.role_name, r.kind, r.rel,
                                     r.priv, r.col);
  end loop;
end $reset$;

do $verify$
declare left_over text;
begin
  select string_agg(format('%s %s %s on %s%s', role_name, priv, kind, rel,
                           coalesce(' (' || col || ')', '')), '; '
                    order by role_name, rel, priv)
    into left_over
    from pg_temp.db_test_priv_drift();
  if left_over is not null then
    raise exception 'privilege reset did not restore: %', left(left_over, 500);
  end if;
end $verify$;
