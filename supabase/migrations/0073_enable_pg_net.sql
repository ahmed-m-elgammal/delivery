-- 0073: turn on pg_net, which the order status push needs (0047). The
-- dispatch trigger calls net.http_post to reach the send-push function; with
-- no pg_net it skips silently and the notification stays pending, which is
-- what marketak-test did. Guarded like 0062: where the extension cannot be
-- installed this does nothing and pushes stay pending, as 0047 designed.
-- Re-running is safe.
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_net') then
    create extension if not exists pg_net;
  else
    raise notice 'pg_net is not available here; order status pushes stay pending';
  end if;
end;
$$;
