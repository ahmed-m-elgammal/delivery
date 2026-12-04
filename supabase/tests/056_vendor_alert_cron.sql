-- 0062: the sweep is scheduled where pg_cron exists, and the migration is a
-- no-op where it does not. Read only; rolls back.
reset role;
begin;
select t_assert(
  case when exists (select 1 from pg_extension where extname = 'pg_cron')
    then exists (select 1 from cron.job where jobname = 'vendor-alert-sweep')
    else true end,
  'with pg_cron installed the sweep job exists');
rollback;
