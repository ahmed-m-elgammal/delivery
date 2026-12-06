-- 0117: PROBE ONLY, never merge. Runs in the pull-request container, which is
-- the only database that has migration 0117.
reset role;
begin;
select t_assert((select count(*) from pg_proc where proname = 'ci_hermetic_probe') = 1,
  'the branch migration 0117 was applied in this database');
set role authenticated;
select t_assert(ci_hermetic_probe() = 'hermetic', 'authenticated can call the probe');
reset role;
select t_assert(not has_function_privilege('anon', 'ci_hermetic_probe()', 'execute'),
  'anon cannot call the probe');
rollback;
