-- 0062: run sweep_vendor_alerts() every minute with pg_cron, when the
-- extension is available (Supabase free includes it). Guarded: where pg_cron
-- cannot be installed this migration does nothing and the sweeper stays
-- callable by an admin. No cost: it is one cheap indexed query a minute.
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    -- same job name replaces the schedule, so re-running is safe
    perform cron.schedule('vendor-alert-sweep', '* * * * *', 'select public.sweep_vendor_alerts()');
  else
    raise notice 'pg_cron is not available here; vendor alert sweep is not scheduled';
  end if;
end $$;
