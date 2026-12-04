-- 0062: the sweep is scheduled where pg_cron exists, and the migration is a
-- no-op where it does not. Read only; rolls back.
reset role;
begin;
do $t$
declare
  v_found boolean;
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    execute 'select exists (select 1 from cron.job where jobname = ''vendor-alert-sweep'')' into v_found;
    if not v_found then
      raise exception 'pg_cron is installed but the vendor-alert-sweep job is missing';
    end if;
  end if;
end $t$;
rollback;
