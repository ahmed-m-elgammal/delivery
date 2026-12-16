-- 0202: a released hold is no longer a hold.
--
-- 0198 releases a hold by writing orders.call_confirmed_at, and left
-- needs_confirmation_call true. Every SQL copy of the rule asks both columns
-- (kpi_order_held 0068:62, the hold sync 0025:13, the held list 0201), so the
-- database was right - but admin_order_json sends only needs_confirmation_call
-- as needsConfirmationCall, so the admin card kept the "needs you" pill ahead of
-- every other state, kept offering the release action on an order that was
-- already released, and answered already_confirmed when an admin pressed it,
-- which the card words as "This order is already closed" on an order that is
-- open and moving.
--
-- Clearing the flag on release is the smaller fix and the stronger one: the
-- column then means what its name says for every reader, present and future, and
-- call_confirmed_at with call_confirmed_by stay the record that the order was
-- held and who released it. It is a trigger rather than a line in 0198 because
-- the invariant belongs to the table: any path that releases a hold has to end
-- with the flag down, not only the one RPC that does it today.
--
-- The flag has to come down in a BEFORE trigger, not after: 0025's
-- orders_sync_hold_flags is an AFTER trigger on the same columns and un-holds the
-- parts from whatever NEW carries, so it must see the cleared flag.

create or replace function orders_clear_hold_on_release() returns trigger
language plpgsql as $$
begin
  if new.call_confirmed_at is not null and old.call_confirmed_at is null then
    new.needs_confirmation_call := false;
  end if;
  return new;
end;
$$;

comment on function orders_clear_hold_on_release() is
  'A hold that has been released is not a hold: clears needs_confirmation_call when call_confirmed_at is set, so no reader has to know to ask both columns (0202).';

create trigger orders_clear_hold_on_release
  before update of call_confirmed_at on orders
  for each row execute function orders_clear_hold_on_release();

-- Orders released before this migration still carry the flag. call_confirmed_at
-- is the record that they were held, so nothing is lost by clearing it.
update orders
   set needs_confirmation_call = false
 where needs_confirmation_call
   and call_confirmed_at is not null;
