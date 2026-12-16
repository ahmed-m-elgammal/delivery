-- A re-link to the vendor a rider is already on is not an event.
--
-- 0210 makes admin_link_rider write an audit row, because linking decides whose
-- orders that rider is offered and the trail had nothing. But it writes
-- unconditionally: the same call made twice, or a dashboard that sends the
-- current vendor back, puts a second identical row on the trail. A trail where
-- one change reads as two is worse than no trail - the next admin reading it
-- cannot tell a real re-link from a double click, and "who linked this rider to
-- this vendor" stops having one answer.
--
-- So compare first and return before any write. The comparison is the pair the
-- function actually maintains, not just riders.vendor_id: a rider whose column
-- agrees but whose vendor_riders row is missing is still repaired, because that
-- row is what the dispatch query reads.
--
-- Numbered 0211: the number is allocated centrally, and it was given after this
-- file was written, so the filename carries no number and the dashboard lane's
-- renumber commit is what puts 0211 on it. Until then the name says what the
-- file does.
--
-- Verified by supabase/tests/053_admin_riders_settlements.sql: the second
-- identical link leaves the row count alone, and the link, the relink and the
-- unlink still each write exactly one row.

create or replace function admin_link_rider(p_user uuid, p_vendor uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_current uuid;
begin
  perform money_require_admin();
  if not exists (select 1 from riders where user_id = p_user) then perform money_fail('not_a_rider'); end if;
  if p_vendor is not null and not exists (select 1 from vendors where id = p_vendor) then
    perform money_fail('vendor_not_found');
  end if;
  -- nothing to change: the rider is already on this vendor and the dispatch
  -- row is already there. Return before the writes and before the audit row.
  select vendor_id into v_current from riders where user_id = p_user;
  if v_current is not distinct from p_vendor
     and (p_vendor is null
          or exists (select 1 from vendor_riders where rider_id = p_user and vendor_id = p_vendor)) then
    return;
  end if;
  -- a rider belongs to at most one vendor (rules-v1: a linked rider takes only that vendor's orders)
  delete from vendor_riders where rider_id = p_user and vendor_id is distinct from p_vendor;
  if p_vendor is not null then
    insert into vendor_riders (vendor_id, rider_id, linked_by) values (p_vendor, p_user, v_uid)
    on conflict do nothing;
  end if;
  update riders set vendor_id = p_vendor where user_id = p_user;
  -- a null vendor is the unlink, and it is the change worth recording just as
  -- much as the link: it decides whose orders the rider stops being offered
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_link_rider', 'riders', p_user::text,
          jsonb_build_object('rider_id', p_user, 'vendor_id', p_vendor));
end $$;

comment on function admin_link_rider(uuid, uuid) is
  'Link a rider to a vendor, or unlink with a null vendor. Writes an audit_log row for a change, and nothing at all when the link already says this (0210).';
