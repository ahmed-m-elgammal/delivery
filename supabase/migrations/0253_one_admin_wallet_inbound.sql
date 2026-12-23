-- 0253: one admin_wallet_inbound, not three.
--
-- A function's signature is created, not replaced. `create or replace` with one
-- more argument makes a second function beside the first, and the old one only
-- goes away if something drops it by its own signature.
--
-- That is what the file history does: 0239 created (text, int); 0245 created
-- (text, int, text) and dropped the first; 0246 re-created (text, int, text);
-- 0252 created (text, int, text, int) and dropped the third. On a database
-- built from nothing that leaves exactly one function.
--
-- The test project did not get there. It holds all three at once, because a
-- project that applied an earlier draft of one of those files keeps the
-- function that draft created - the drop added to the file afterwards never ran
-- there. With three of them a two-argument call is ambiguous, and the SQL suite
-- said so: 239's `admin_wallet_inbound(null, 50)` and 246's own call both failed
-- with "function admin_wallet_inbound(unknown, integer) is not unique".
--
-- So every superseded signature is dropped here by name, oldest first. The
-- four-argument function 0252 defines is the one that stays, and the guard at
-- the end fails this migration rather than leaving a database where a call can
-- pick the wrong one.
--
-- The rule for the next function that gains a parameter: drop the signature you
-- are superseding in the same migration that creates the new one, and drop it
-- by its exact argument types. A later drop is a drop that some database has
-- already skipped.

drop function if exists admin_wallet_inbound(text, int);
drop function if exists admin_wallet_inbound(text, int, text);

-- exactly one, and it is the one with the page's offset
do $$
declare
  v_sigs text;
begin
  select string_agg(p.oid::regprocedure::text, ', ' order by p.oid::regprocedure::text)
    into v_sigs
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public'
     and p.proname = 'admin_wallet_inbound';
  if v_sigs is distinct from 'admin_wallet_inbound(text,integer,text,integer)' then
    raise exception 'admin_wallet_inbound is not the one function it should be: %',
      coalesce(v_sigs, 'missing');
  end if;
end $$;
