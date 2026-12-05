-- Put the authenticated role's grants back to the snapshot taken before the
-- first test file ran (tools/sql/db_test_privilege_snapshot.sql). The runner
-- emits this after every file, so a blanket grant in one file is not visible
-- to the next file's privilege assertions.
--
-- It moves only what differs from the snapshot: grants the file added are
-- revoked, grants the file removed are handed back. Nothing else is touched,
-- so a file that grants what it needs keeps working, and a file that leans on
-- a wider grant than the migrations give it now fails on its own line instead
-- of passing on a neighbour's leftovers.
--
-- reset role first: a file that ends while still set to authenticated would
-- otherwise make every statement below run as authenticated, where revoking
-- its own grants is not allowed.
reset role;

do $reset$
declare
  r record;
begin
  for r in
    select * from pg_temp.db_test_current_privs()
    except
    select rel, kind, priv, col from pg_temp.db_test_priv_baseline
  loop
    execute pg_temp.db_test_priv_sql('revoke', r.kind, r.rel, r.priv, r.col);
  end loop;

  for r in
    select rel, kind, priv, col from pg_temp.db_test_priv_baseline
    except
    select * from pg_temp.db_test_current_privs()
  loop
    execute pg_temp.db_test_priv_sql('grant', r.kind, r.rel, r.priv, r.col);
  end loop;
end $reset$;
