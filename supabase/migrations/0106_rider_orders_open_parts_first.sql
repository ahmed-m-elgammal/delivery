-- 0106: rider_orders builds a card for the parts it will show, not for every
-- part the rider has ever carried.
--
-- 0100 asks for the rider's non-terminal parts and keeps the ones
-- rider_card_json can draw with `and rider_card_json(p.id) is not null`. That
-- filter runs per candidate row, so a rider with 600 parts in history paid 600
-- card builds (each one joins orders, vendors, branches and users, aggregates
-- order_items and probes the ledger through order_fee_ledgered) to return
-- nothing: 24 ms of work over 599 delivered parts, and the aggregate then built
-- the surviving cards a second time. The rider app reads this on a 30 second
-- timer, so that cost was paid on every poll.
--
-- Two changes, both about when the card is built.
--
-- 1. The three conditions that make a card null for a part that is already the
--    caller's are written into the part query instead: fulfilment,
--    delivery_mode and is_held. rider_card_json's fourth condition, an approved
--    rider role, is the guard above. A part that passes all four draws a card,
--    so the list is the same list.
-- 2. open_parts is `materialized`, because without it the planner pushes the
--    card expression back down into the scan's filter and re-creates the
--    problem this file fixes: measured, 24 ms with the CTE inlined versus
--    4 ms materialized on the same rider.
--
-- The `card is not null` in the outer select keeps the old guarantee if
-- rider_card_json ever grows a fifth reason to answer null.
create or replace function rider_orders() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  if not exists (select 1 from user_roles ur where ur.user_id = v_uid
                  and ur.role = 'rider' and ur.status = 'approved') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'orders', coalesce((
      with open_parts as materialized (
        select p.id, p.ready_at, p.created_at
          from order_parts p
          join status_steps ss on ss.flow_code = p.flow_code
                              and ss.code = p.status_code
         where p.rider_id = v_uid and not ss.is_terminal
           and p.fulfilment = 'delivery'
           and p.delivery_mode = 'platform_riders'
           and not p.is_held)
      select jsonb_agg(c.card order by c.ready_at nulls last, c.created_at, c.id)
        from (select q.id, q.ready_at, q.created_at, rider_card_json(q.id) as card
                from open_parts q) c
       where c.card is not null), '[]'::jsonb),
    'has_active_part', rider_has_active_part(v_uid),
    'server_time', now());
end;
$$;
