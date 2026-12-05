-- 0081: order_parts must reach Realtime. Read-only, and it skips where the
-- publication does not exist (plain Postgres in the CI service). Rolls back.
reset role;
begin;

do $t$
declare
  v_pub oid;
begin
  select oid into v_pub from pg_publication where pubname = 'supabase_realtime';
  if v_pub is null then
    raise notice 'no supabase_realtime publication here: nothing to check';
    return;
  end if;
  perform t_assert(
    exists (select 1 from pg_publication_rel pr
              join pg_class c on c.oid = pr.prrelid
             where pr.prpubrelid = v_pub
               and c.relnamespace = 'public'::regnamespace
               and c.relname = 'order_parts'),
    'order_parts is a direct member of supabase_realtime');
  perform t_assert(
    (select bool_and(pr.prpubinsert and pr.prpubupdate and pr.prpubdelete)
       from pg_publication_rel pr
       join pg_class c on c.oid = pr.prrelid
      where pr.prpubrelid = v_pub
        and c.relnamespace = 'public'::regnamespace
        and c.relname = 'order_parts'),
    'order_parts publishes inserts, updates and deletes, so a change reaches Realtime');
end $t$;

reset role;
rollback;
