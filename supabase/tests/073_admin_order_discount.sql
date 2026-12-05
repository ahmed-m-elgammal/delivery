-- 0079: the admin order card carries what the order gave away, the discount in
-- piasters and the promo code. Rolls back. Ids use the d150 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- orders left by earlier tests would fill the first page: move them far back
update orders set placed_at = placed_at - interval '3 years';

insert into auth.users (id) values
  ('d1500000-0000-4000-8000-000000000001'), ('d1500000-0000-4000-8000-000000000002'),
  ('d1500000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('d1500000-0000-4000-8000-000000000001', 'google', true, 'Admin 79', null),
  ('d1500000-0000-4000-8000-000000000002', 'google', true, 'Cust 79', '01000079001'),
  ('d1500000-0000-4000-8000-000000000003', 'google', true, 'No roles 79', null);
insert into user_roles (user_id, role, status) values
  ('d1500000-0000-4000-8000-000000000001', 'admin', 'approved');

insert into promos (id, code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by, reuse_mode)
values ('d1502000-0000-4000-8000-000000000001', 'disc79', 'platform', 'products', 'fixed', 3000,
        now() - interval '1 day', now() + interval '30 days', 'active', 'platform', 'single_use');

-- O1 used the code (100 + 20 delivery, 30 off, pays 90); O2 used no promo
insert into orders (id, customer_id, items_total, delivery_fee_total, discount_total, total_payable, promo_id, derived_status) values
  ('d1503000-0000-4000-8000-000000000001', 'd1500000-0000-4000-8000-000000000002',
   10000, 2000, 3000, 9000, 'd1502000-0000-4000-8000-000000000001', 'placed'),
  ('d1503000-0000-4000-8000-000000000002', 'd1500000-0000-4000-8000-000000000002',
   5000, 1000, 0, 6000, null, 'placed');

create or replace function t_disc79(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_disc79(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"d1500000-0000-4000-8000-000000000003"}', false);
select t_assert(t_disc79($q$select admin_order_row('d1503000-0000-4000-8000-000000000001')$q$) = 'admin_orders:not_admin',
  'a caller who is not an admin still gets nothing');

select set_config('request.jwt.claims', '{"sub":"d1500000-0000-4000-8000-000000000001"}', false);

select t_assert((admin_order_row('d1503000-0000-4000-8000-000000000001') ->> 'discountPiasters')::int = 3000,
  'the card carries the discount in piasters');
select t_assert(admin_order_row('d1503000-0000-4000-8000-000000000001') ->> 'promoCode' = 'disc79',
  'the card carries the promo code the order used');
select t_assert((admin_order_row('d1503000-0000-4000-8000-000000000001') ->> 'totalPiasters')::int = 9000,
  'the total stays the discounted total the customer pays');

select t_assert((admin_order_row('d1503000-0000-4000-8000-000000000002') ->> 'discountPiasters')::int = 0,
  'an order without a promo has a zero discount');
select t_assert(admin_order_row('d1503000-0000-4000-8000-000000000002') -> 'promoCode' = 'null'::jsonb,
  'an order without a promo has no code, not an empty one');

-- the list and the board read the same card shape
select t_assert((select count(*) from jsonb_array_elements(admin_orders_page(null, null, 50) -> 'rows') r
                  where r ->> 'id' = 'd1503000-0000-4000-8000-000000000001'
                    and (r ->> 'discountPiasters')::int = 3000 and r ->> 'promoCode' = 'disc79') = 1,
  'the orders list carries the discount and the code');
select t_assert((select count(*) from jsonb_array_elements(admin_open_orders(500)) r
                  where r ->> 'id' = 'd1503000-0000-4000-8000-000000000002'
                    and (r ->> 'discountPiasters')::int = 0 and r -> 'promoCode' = 'null'::jsonb) = 1,
  'the live board carries the discount and no code');

reset role;
rollback;
