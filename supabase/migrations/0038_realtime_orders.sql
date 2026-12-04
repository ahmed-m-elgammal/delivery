-- Realtime for the customer's own order (Ali, 52847765: live updates come
-- from Realtime subscriptions, never polling).
--
-- Postgres Changes only delivers rows for tables that are in the realtime
-- publication. Two tables go in: orders (the header status and the ETA) and
-- order_events (the steps the tracking screen draws). Realtime still applies
-- the RLS read policies per subscriber, so a customer receives only rows the
-- policies already let them read: orders_customer and order_events_read both
-- key on the order's own customer. Nothing else is published here: catalog,
-- settings and history stay plain reads.

do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;

  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public' and tablename = 'orders'
  ) then
    alter publication supabase_realtime add table public.orders;
  end if;

  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public' and tablename = 'order_events'
  ) then
    alter publication supabase_realtime add table public.order_events;
  end if;
end;
$$;
