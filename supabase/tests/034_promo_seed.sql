-- 0041: the launch promo codes are there and price correctly. Rolls back.
begin;
create temp table promo_seed_items(j jsonb);
insert into promo_seed_items values
  ('[{"vendor_id": "b4b4b4b4-0000-0000-0000-000000000001", "line_total": 20000}]');
insert into auth.users (id) values ('b5b5b5b5-0000-0000-0000-000000000001');
insert into users (id, auth_provider) values ('b5b5b5b5-0000-0000-0000-000000000001', 'google');

select t_assert((select count(*) from promos where upper(code) in ('WELCOME10', 'FREEDEL')) = 2,
  'both launch codes are seeded');
select t_assert((select bool_and(status = 'active' and source = 'platform')
                   from promos where upper(code) in ('WELCOME10', 'FREEDEL')),
  'both are active platform promos');

create function ps_price(p_code text, p_fee bigint default 2500)
returns jsonb language sql as $$
  select price_promo(p_code, 'b5b5b5b5-0000-0000-0000-000000000001',
                     (select j from promo_seed_items), p_fee, 0, now())
$$;

select t_assert((ps_price('welcome10') ->> 'valid')::boolean, 'welcome10 is valid, case-insensitive');
select t_assert((ps_price('WELCOME10') ->> 'discount_products')::bigint = 2000,
  'welcome10 takes ten percent of the items');
select t_assert((ps_price('FREEDEL') ->> 'discount_delivery')::bigint = 2500,
  'freedel takes the whole delivery fee');
rollback;
