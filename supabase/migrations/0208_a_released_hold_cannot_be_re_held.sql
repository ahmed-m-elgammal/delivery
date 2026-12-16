-- 0208: a released hold cannot be re-held by the flag alone.
--
-- 0202 makes a release clear needs_confirmation_call in a BEFORE trigger, and
-- 0025's AFTER trigger un-holds the parts from the same statement, so the two
-- columns agree in the one direction written today. Nothing stops the other: a
-- future write that sets needs_confirmation_call on an order whose
-- call_confirmed_at is already set. That order would be held by the flag, hidden
-- from the vendor board and the stuck list by 0025, and absent from the held list
-- and its partial index (0203), which both ask for call_confirmed_at is null -
-- held and unfindable, silently.
--
-- The constraint makes the guarantee structural rather than remembered, and it is
-- what lets 0203's predicate be treated as stable by whoever reads it next. It
-- runs after 0202's backfill, which is the only place it could have failed.
--
-- Added validated, not NOT VALID: the backfill leaves no row that violates it, so
-- the scan is cheap and the constraint is trusted from its first statement.
--
-- Numbered 0208, not 0204 or 0207: 0204-0206 are the rider access-code work on
-- another branch and 0207 is the vendor branding change. The numbers are
-- allocated centrally now, because two branches can each be green on their own
-- and still collide the moment the second one lands.

alter table orders
  add constraint orders_released_hold_is_not_held
  check (not (needs_confirmation_call and call_confirmed_at is not null));

comment on constraint orders_released_hold_is_not_held on orders is
  'A hold that has been released is not a hold: the flag cannot be set once call_confirmed_at is (0202, 0208).';
