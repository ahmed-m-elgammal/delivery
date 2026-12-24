-- Realtime publishes the customer's own order and its events (0038), the
-- vendor's order parts (0050) and the shop's own notification rows (0280), and
-- nothing else. The RLS policies decide which rows each subscriber receives;
-- this test guards the table list so the published surface cannot grow by
-- accident.
select t_assert(
  exists (select 1 from pg_publication where pubname = 'supabase_realtime'),
  'the realtime publication exists');

select t_assert(
  exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public' and tablename = 'orders'),
  'orders is published through realtime');

select t_assert(
  exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public' and tablename = 'order_events'),
  'order_events is published through realtime');

select t_assert(
  exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public' and tablename = 'notifications'),
  'notifications is published, so the vendor bell updates live (0280)');

select t_assert(
  (select array_agg(tablename::text order by tablename) from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public')
    = array['notifications', 'order_events', 'order_parts', 'orders'],
  'exactly those four tables are published');

-- both published tables keep RLS on, which is what scopes the stream to the
-- customer's own order
select t_assert(
  (select bool_and(c.relrowsecurity)
     from pg_class c
     join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname in ('orders', 'order_events', 'order_parts', 'notifications')),
  'the published tables have RLS enabled');
