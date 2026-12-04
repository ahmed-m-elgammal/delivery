-- 0056: the vendor missed-order alert (rules-v1 section 5: an order not
-- accepted within vendor_alert_min raises an alert for Marketak, repeating
-- every vendor_alert_repeat_min until the vendor acts). Nothing wrote alerts
-- rows before this. sweep_vendor_alerts() is the one writer. It is meant to be
-- called on a schedule (service role) and by an admin on demand. Both minutes
-- are settings, not constants. Also the board's lookup index.

create index if not exists order_parts_branch_status_idx on order_parts (branch_id, status_code);

create or replace function sweep_vendor_alerts()
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_wait numeric := coalesce(setting_num('vendor_alert_min'), 2);
  v_repeat numeric := coalesce(setting_num('vendor_alert_repeat_min'), 2);
  v_new int;
  v_repeated int;
  v_resolved int;
begin
  -- a signed-in caller must be an admin; with no session it is the scheduler
  if (select auth.uid()) is not null and not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  -- the vendor acted, or the part left the waiting state: close the alert
  update alerts a set resolved_at = now()
  where a.resolved_at is null and a.kind = 'vendor_not_accepted'
    and not exists (select 1 from order_parts p
                    where p.id = a.part_id and p.status_code = 'placed' and p.accepted_at is null);
  get diagnostics v_resolved = row_count;

  -- a waiting part past its window with no open alert gets one, fired now
  insert into alerts (kind, part_id, due_at, fired_at)
  select 'vendor_not_accepted', p.id,
         coalesce(p.release_at, p.created_at) + make_interval(mins => v_wait::int), now()
  from order_parts p
  where p.status_code = 'placed' and p.accepted_at is null
    and coalesce(p.release_at, p.created_at) + make_interval(mins => v_wait::int) <= now()
    and not exists (select 1 from alerts a
                    where a.part_id = p.id and a.kind = 'vendor_not_accepted' and a.resolved_at is null);
  get diagnostics v_new = row_count;

  -- an open alert that has been quiet for the repeat interval fires again
  update alerts set fired_at = now()
  where kind = 'vendor_not_accepted' and resolved_at is null
    and fired_at is not null and fired_at + make_interval(mins => v_repeat::int) <= now();
  get diagnostics v_repeated = row_count;

  return jsonb_build_object('new', v_new, 'repeated', v_repeated, 'resolved', v_resolved);
end $$;

revoke execute on function sweep_vendor_alerts() from public, anon;
grant execute on function sweep_vendor_alerts() to authenticated;
