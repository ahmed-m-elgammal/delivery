-- 0248: what a payment method is, and whether the rider collects at the door.
--
-- Ali, 21 Dec 2026: "keep the vendor as it is, I collect the money then I send it
-- to them later, but the rider needs to get his fee and know that he gets the fee
-- on this order from me." And he wants Paymob, Fawry or anything else later to
-- cost almost nothing to add.
--
-- So a payment method is a row with a flag, not a name the code tests for.
-- collects_at_door is true for cash on delivery and false for everything that is
-- paid before the rider arrives: the wallet today, and every gateway later. The
-- rider's cash figure, the ledger's cash entry and the rider's confirmation all
-- read this flag, so adding Paymob is adding a row here and nothing else.
--
-- Cash on delivery is the only method that exists today (0006:10 allows only
-- 'cash'), so this also widens the column from a check to a foreign key. A method
-- that is not a row cannot be ordered, which is the property we want: the list of
-- methods is data.

create table if not exists payment_methods (
  code text primary key,
  -- what the customer sees, in both languages; the app owns the final wording,
  -- this is what an admin screen or a receipt can fall back to
  label jsonb not null default '{}'::jsonb,
  -- the flag everything reads: does the rider take money at the door?
  collects_at_door boolean not null,
  -- offered to customers yet?
  active boolean not null default false,
  sort int not null default 100,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on column payment_methods.collects_at_door is
  'True only for a method where the rider takes money at the door. Everything prepaid is false, and every place that used to test for cash reads this instead.';
comment on table payment_methods is
  'The payment methods an order may carry. Adding a gateway is adding a row with collects_at_door = false, not editing the rider or the ledger.';

create trigger payment_methods_updated_at before update on payment_methods
  for each row execute function set_updated_at();

alter table payment_methods enable row level security;
create policy payment_methods_read on payment_methods for select using (true);
create policy payment_methods_admin_write on payment_methods for all
  using (is_admin()) with check (is_admin());
grant select on payment_methods to anon, authenticated, service_role;

insert into payment_methods (code, label, collects_at_door, active, sort) values
  ('cash',   '{"ar": "كاش عند الاستلام", "en": "Cash on delivery"}', true,  true,  10),
  -- the wallet exists and an order may carry it; what keeps it off a customer's
  -- screen is wallet_customer_payments_enabled (0247), not this flag
  ('wallet', '{"ar": "فودافون كاش", "en": "Vodafone Cash"}',         false, true,  20),
  -- rows for the gateways Ali named, inactive and not collectable at the door.
  -- Nothing reads them yet; they are here so that turning one on is an update
  -- rather than a schema change.
  ('paymob', '{"ar": "بيموب", "en": "Paymob"}',   false, false, 30),
  ('fawry',  '{"ar": "فوري", "en": "Fawry"}',     false, false, 40),
  ('instapay', '{"ar": "إنستاباي", "en": "InstaPay"}', false, false, 50),
  ('card',   '{"ar": "بطاقة", "en": "Card"}',     false, false, 60)
on conflict (code) do nothing;

-- the column becomes a reference to that table, so a method is a row
alter table orders drop constraint if exists orders_payment_method_check;
alter table orders
  add constraint orders_payment_method_fk foreign key (payment_method)
  references payment_methods (code) on update cascade;

-- the checkout may only choose an active method
create or replace function order_method_is_offerable() returns trigger
language plpgsql as $$
begin
  if not exists (select 1 from payment_methods m where m.code = new.payment_method and m.active) then
    raise exception 'payment method % is not offered', new.payment_method using errcode = '23514';
  end if;
  return new;
end $$;

create trigger orders_payment_method_offerable
  before insert on orders
  for each row execute function order_method_is_offerable();

-- does this method take money at the door? One place asks the question, so a
-- caller never has to know which method is which.
create or replace function method_collects_at_door(p_code text) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select m.collects_at_door from payment_methods m where m.code = p_code), true)
$$;

comment on function method_collects_at_door(text) is
  'Whether the rider takes money at the door for this method. Unknown codes answer true: an order we cannot classify must be treated as cash, which is the safe direction for the rider.';

revoke execute on function method_collects_at_door(text) from public, anon;
grant execute on function method_collects_at_door(text) to authenticated, service_role;
