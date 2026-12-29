-- 0379: the total the customer sees drops when a part is refused.
--
-- A refused part ends the food it carried, and nothing on the refusal path
-- rewrote `orders.total_payable`: the vendor's reject wrote one order_events
-- row, `order_part_outcome` wrote its decision and the money writer its ledger
-- lines, and the column kept the number the order was placed with. The card on
-- the tracking screen prints `orders.total_payable` through the orders read, so
-- a customer whose shop refused one bag of a two-shop order kept reading the
-- full total for the rest of the order's life, and the rider collected less at
-- the door than the screen said. Cash on delivery turns that difference into an
-- argument on the customer's doorstep.
--
-- Where the truth lives: here, in the column, not in the read. `total_payable`
-- is not a display number. The admin order card (0217) and the KPI average read
-- the order's own total, and `place_order`'s guard (0366) compares the next
-- order against what the customer saw. (The settlements are not in that list:
-- they read per-part money, `vendor_payable` and commission, and no settlement
-- migration reads `orders.total_payable`.) A read-time derivation would leave
-- every one of those readers on the old number and the next reader added wrong
-- again. So one function answers "what does this order owe now", and the column
-- is set to it.
--
-- It is a snapshot, not a subtraction. A subtraction would be wrong on the
-- second refusal: the part's money would come off a total that had already lost
-- it once. The snapshot counts only the parts still standing, so it gives the
-- same answer however many times it runs, in whatever order the parts end.
--
-- What it counts: each live part's own money (its items minus the vendor and
-- promo shares booked on it, which is the same figure 0105 hands the rider as
-- cash), plus the delivery fee while a live part still has to be delivered, and
-- zero when nothing is left standing. The fee stays after one refusal of two
-- because the rest of the order is still coming to the door; it goes when there
-- is no door left to come to, because nobody collects cash for an order that no
-- longer exists.
--
-- Where it fires: on the order_events insert that ends a part - the vendor's
-- reject (0315's order_part_advance), the automatic confirmation's reject, and
-- every `refused` outcome through order_part_outcome (0214:146), which is the
-- door a rider, an admin or the customer comes through. A cancel is deliberately
-- not included: a cancelled order keeps the total it was placed with today, and
-- changing that would move the KPI averages this file is not asked to touch.
--
-- A correction does not move the total, and that is a stated gap rather than a
-- mistake. 0221's admin_change_outcome writes no order_events row and leaves the
-- part refused, so nothing here fires; a corrected part stays refused and its
-- food is not coming, while whatever the customer still owes on it becomes a
-- ledger debt through the outcome's payer columns. If un-refusing a part should
-- put the money back on the total, that is a change to the correction path
-- itself and Ali's call, not something this trigger can decide.
--
-- What it does not do: it never cancels the rest of the order. A refusal ends
-- its own part and the other parts keep their steps, their riders and their
-- food; 0099's rule that a refusal ends the container it belongs to is decided
-- by the status machine, not here.

create or replace function order_total_after_refusal(
  p_order_id uuid,
  p_ending_part_id uuid default null
)
returns bigint
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $$
  with live as (
    select p.items_total,
           coalesce(p.vendor_discount, 0) as vendor_discount,
           coalesce(p.promo_discount, 0) as promo_discount,
           p.fulfilment
      from order_parts p
     where p.order_id = p_order_id
       and p.status_code not in ('cancelled', 'rejected', 'refused')
       -- the part whose ending event is being written is out of the count
       -- whether or not the status machine has moved it yet: two triggers on
       -- the same insert fire in name order, and this one must not depend on
       -- which of them ran first
       and (p_ending_part_id is null or p.id <> p_ending_part_id)
  )
  select case
           when not exists (select 1 from live) then 0::bigint
           else greatest(
                  0::bigint,
                  coalesce((select sum(items_total - vendor_discount - promo_discount)::bigint
                              from live), 0)
                  + case when exists (select 1 from live where fulfilment = 'delivery')
                         then o.delivery_fee_total - coalesce(o.delivery_discount, 0)
                         else 0 end)::bigint
         end
    from orders o
   where o.id = p_order_id
$$;

revoke execute on function public.order_total_after_refusal(uuid, uuid) from public;
do $acl$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function public.order_total_after_refusal(uuid, uuid) from authenticated;
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function public.order_total_after_refusal(uuid, uuid) from anon;
  end if;
end $acl$;

create or replace function order_events_reprice_the_order()
returns trigger
language plpgsql
volatile
security definer
set search_path to 'public', 'pg_temp'
as $$
begin
  -- one way in: the event that ends a part. Nothing advances a refused or
  -- rejected part - both are terminal in the status machine - so a later event
  -- for the same part is not a path this product has, and the trigger does not
  -- pretend to handle one.
  if new.status_code in ('rejected', 'refused') then
    update orders
       set total_payable = order_total_after_refusal(new.order_id, new.part_id)
     where id = new.order_id;
  end if;
  return null;
end;
$$;

-- A trigger function carries the default PUBLIC EXECUTE like every function
-- Postgres creates, and this one is definer-rights and writes money: no app
-- role has any business calling it. Revoked in the same shape 0060 uses for
-- order_events_write_ledger, the nearest neighbour on this table. A trigger
-- does not need EXECUTE to fire - it runs as the function's owner - so the app
-- loses nothing, and with no grant the ACL snapshot has no line to record.
do $$
begin
  revoke all on function order_events_reprice_the_order() from public;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function order_events_reprice_the_order() from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke all on function order_events_reprice_the_order() from authenticated;
  end if;
end $$;

drop trigger if exists order_events_reprice on order_events;
create trigger order_events_reprice
  after insert on order_events
  for each row
  execute function order_events_reprice_the_order();

-- No backfill, on purpose. Orders already refused keep the total they were
-- left with: repricing them here would rewrite money on closed orders, and the
-- ledger audit compares the order's total with the entries it wrote at the
-- time. That is Ali's call, not a migration's, and it belongs in its own
-- change with the audit looked at. From this file on, every new refusal lands
-- on the right number.
