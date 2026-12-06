-- 0117: PROBE ONLY, never merge. This file exists on the branch
-- ci/hermetic-db-tests-probe to show that the pull-request database job
-- (ci.yml, job marketak-test) applies a migration that only this branch has,
-- runs its test, and leaves the shared project's ledger untouched.
create or replace function ci_hermetic_probe() returns text
language sql immutable set search_path = public as $$ select 'hermetic'::text $$;
comment on function ci_hermetic_probe() is
  'PROBE ONLY: proves a branch migration reaches the pull-request container and nowhere else. Never merge.';
revoke execute on function ci_hermetic_probe() from public;
grant execute on function ci_hermetic_probe() to authenticated;
