-- 0025: cached hold flag on order_parts (performance review). RLS policies
-- on order_parts, order_items, order_events and order_item_price_events
-- called order_is_held(order_id) per row; they now read the cached
-- order_parts.is_held, kept in sync by triggers on orders and on part
-- insert. order_is_held is dropped: one mechanism, one source of truth.

alter table order_parts add column is_held boolean not null default false;

create or replace function sync_part_hold_flags() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update order_parts
     set is_held = (new.needs_confirmation_call and new.call_confirmed_at is null)
   where order_id = new.id;
  return new;
end;
$$;
create trigger orders_sync_hold_flags
  after insert or update of needs_confirmation_call, call_confirmed_at on orders
  for each row execute function sync_part_hold_flags();

create or replace function set_part_hold_flag() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  select (o.needs_confirmation_call and o.call_confirmed_at is null)
    into new.is_held
    from orders o where o.id = new.order_id;
  return new;
end;
$$;
create trigger order_parts_set_hold
  before insert on order_parts
  for each row execute function set_part_hold_flag();

update order_parts p
   set is_held = (o.needs_confirmation_call and o.call_confirmed_at is null)
  from orders o where o.id = p.order_id;

drop policy order_parts_read on order_parts;
create policy order_parts_read on order_parts for select using (
  rider_id = (select auth.uid())
  or (is_vendor_member(vendor_id) and not is_held)
  or exists (select 1 from orders o where o.id = order_parts.order_id
             and o.customer_id = (select auth.uid()))
  or is_admin());
drop policy order_items_read on order_items;
create policy order_items_read on order_items for select using (
  exists (select 1 from order_parts p where p.id = order_items.part_id
          and (p.rider_id = (select auth.uid())
               or (is_vendor_member(p.vendor_id) and not p.is_held)
               or exists (select 1 from orders o where o.id = p.order_id
                          and o.customer_id = (select auth.uid()))))
  or is_admin());
drop policy order_events_read on order_events;
create policy order_events_read on order_events for select using (
  exists (select 1 from orders o where o.id = order_events.order_id
          and (o.customer_id = (select auth.uid()) or is_admin()))
  or exists (select 1 from order_parts p where p.id = order_events.part_id
             and (p.rider_id = (select auth.uid())
                  or (is_vendor_member(p.vendor_id) and not p.is_held))));
drop policy order_item_price_events_read on order_item_price_events;
create policy order_item_price_events_read on order_item_price_events for select using (
  exists (select 1 from order_items i join order_parts p on p.id = i.part_id
          where i.id = order_item_price_events.order_item_id
          and (p.rider_id = (select auth.uid())
               or (is_vendor_member(p.vendor_id) and not p.is_held)))
  or is_admin());

drop function order_is_held(uuid);
