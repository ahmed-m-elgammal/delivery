-- 0019: close Q27 leaks through child tables; fee engine is server-only
-- (review round 2)

-- order_items: vendor staff must not see items of a held flagged order
drop policy order_items_read on order_items;
create policy order_items_read on order_items for select using (
  exists (select 1 from order_parts p where p.id = order_items.part_id
          and (p.rider_id = auth.uid()
               or (is_vendor_member(p.vendor_id) and not order_is_held(p.order_id))
               or exists (select 1 from orders o where o.id = p.order_id
                          and o.customer_id = auth.uid())))
  or is_admin());

-- order_events: same hold for the vendor branch
drop policy order_events_read on order_events;
create policy order_events_read on order_events for select using (
  exists (select 1 from orders o where o.id = order_events.order_id
          and (o.customer_id = auth.uid() or is_admin()))
  or exists (select 1 from order_parts p where p.id = order_events.part_id
             and (p.rider_id = auth.uid()
                  or (is_vendor_member(p.vendor_id)
                      and not order_is_held(p.order_id)))));

-- order_item_price_events: same hold for the vendor branch
drop policy order_item_price_events_read on order_item_price_events;
create policy order_item_price_events_read on order_item_price_events for select using (
  exists (select 1 from order_items i join order_parts p on p.id = i.part_id
          where i.id = order_item_price_events.order_item_id
          and (p.rider_id = auth.uid()
               or (is_vendor_member(p.vendor_id) and not order_is_held(p.order_id))))
  or is_admin());

-- calc_delivery_fee is server-only (review round 2): clients get fee quotes
-- through a future quoting RPC, never by calling the engine directly.
revoke execute on function calc_delivery_fee(jsonb) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function calc_delivery_fee(jsonb) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function calc_delivery_fee(jsonb) from authenticated;
  end if;
end $$;
