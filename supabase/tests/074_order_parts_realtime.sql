-- 0081: order_parts must reach Realtime. Read-only, and it skips where the
-- publication does not exist (plain Postgres in the CI service). Rolls back.
--
-- The flags are the publication's own (pg_publication.pubinsert, pubupdate,
-- pubdelete); pg_publication_rel carries no per-table flags.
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
             where pr.prpubid = v_pub
               and c.relnamespace = 'public'::regnamespace
               and c.relname = 'order_parts'),
    'order_parts is a direct member of supabase_realtime');

  perform t_assert(
    (select p.pubinsert and p.pubupdate and p.pubdelete
       from pg_publication p where p.oid = v_pub),
    'supabase_realtime publishes inserts, updates and deletes');
end $t$;

reset role;
rollback;
