-- 0081: order_parts changes never reached Realtime on the test project.
--
-- The table is a member of the supabase_realtime publication (0050 added it),
-- but membership added later can keep stale flags: prpubinsert / prpubupdate /
-- prpubdelete false on the pg_publication_rel row. The WAL then carries none of
-- the table's changes and no client hears them, filtered or not, while
-- order_events (added in 0038) delivers fine in the same session.
--
-- Re-adding the table rebuilds its membership with the publication's defaults,
-- which is the whole repair. Nothing else changes: no data, no other table, no
-- replica identity. The membership flags are raised as notices before and after
-- so the apply log shows what moved.
--
-- It changes nothing when order_parts is not a direct member of the
-- publication: a membership inherited from FOR ALL TABLES cannot be re-added
-- per table, and a database without the publication (plain Postgres in CI) is
-- left alone.
do $realtime$
declare
  v_flags_sql constant text := $q$
    select coalesce(jsonb_agg(jsonb_build_object(
             'table', c.relname,
             'insert', pr.prpubinsert,
             'update', pr.prpubupdate,
             'delete', pr.prpubdelete) order by c.relname), '[]'::jsonb)::text
      from pg_publication_rel pr
      join pg_class c on c.oid = pr.prrelid
      join pg_publication p on p.oid = pr.prpubrelid
     where p.pubname = 'supabase_realtime'
       and c.relnamespace = 'public'::regnamespace
       and c.relname in ('order_events', 'order_parts', 'orders')$q$;
  v_flags text;
  v_direct boolean;
begin
  execute v_flags_sql into v_flags;
  raise notice 'supabase_realtime flags before: %', v_flags;

  select exists (
    select 1
      from pg_publication_rel pr
      join pg_class c on c.oid = pr.prrelid
      join pg_publication p on p.oid = pr.prpubrelid
     where p.pubname = 'supabase_realtime'
       and c.relnamespace = 'public'::regnamespace
       and c.relname = 'order_parts') into v_direct;

  if v_direct then
    execute 'alter publication supabase_realtime drop table public.order_parts';
    execute 'alter publication supabase_realtime add table public.order_parts';
    raise notice 'order_parts re-added to supabase_realtime';
  else
    raise notice 'order_parts is not a direct member of supabase_realtime: nothing changed';
  end if;

  execute v_flags_sql into v_flags;
  raise notice 'supabase_realtime flags after: %', v_flags;
end
$realtime$;
