-- Put every role's grants on public objects back to the snapshot taken before
-- the first test file ran (tools/sql/db_test_privilege_snapshot.sql). The
-- runner emits this after every file, so a grant in one file is not visible to
-- the next file's privilege assertions, and the API-role guard that runs last
-- reads the state the migrations leave.
--
-- It moves only what differs from the snapshot: grants a file added are
-- revoked, grants a file removed are handed back. Nothing else is touched, so
-- a file that grants what it needs keeps working, and a file that leans on a
-- wider grant than the migrations give it now fails on its own line instead of
-- passing on a neighbour's leftovers.
--
-- The verify block at the end is the part that makes a green mean something:
-- if any difference is still there after the two loops - a role this session
-- cannot alter, a privilege that needs ownership - the suite stops with the
-- role, the object and the privilege named, instead of leaking it forward.
--
-- reset role first: a file that ends while still set to authenticated would
-- otherwise make every statement below run as that role, where revoking its
-- own grants is not allowed.
reset role;

do $reset$
declare
  r record;
begin
  for r in
    select * from pg_temp.db_test_current_privs()
    except
    select * from pg_temp.db_test_priv_baseline
  loop
    execute pg_temp.db_test_priv_sql('revoke', r.role_name, r.kind, r.rel,
                                     r.priv, r.col);
  end loop;

  for r in
    select * from pg_temp.db_test_priv_baseline
    except
    select * from pg_temp.db_test_current_privs()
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
    from (
      (select * from pg_temp.db_test_current_privs()
       except
       select * from pg_temp.db_test_priv_baseline)
      union all
      (select * from pg_temp.db_test_priv_baseline
       except
       select * from pg_temp.db_test_current_privs())
    ) x;
  if left_over is not null then
    raise exception 'privilege reset did not restore: %', left(left_over, 500);
  end if;
end $verify$;
