-- 0040: a cancelled order releases its promo redemption, a delivered one keeps
-- it spent, and a released use stops counting against total_limit. Rolls back.
begin;
insert into vendors (id, type_code, slug, name, status) values
  ('b1b1b1b1-0000-0000-0000-000000000001', 'market', 'pr-market', '{"en": "M"}', 'active');
insert into auth.users (id) values ('b2b2b2b2-0000-0000-0000-000000000001');
insert into users (id, auth_provider) values ('b2b2b2b2-0000-0000-0000-000000000001', 'google');

-- named promo_release_items, not items: a temp table called items shadows
-- public.items for every later file in one session
create temp table promo_release_items(j jsonb);
insert into promo_release_items values
  ('[{"vendor_id": "b1b1b1b1-0000-0000-0000-000000000001", "line_total": 10000}]');

insert into promos (code, source, applies_to, discount_type, value, total_limit,
                    starts_at, expires_at, status, funded_by, reuse_mode) values
 ('PR_ONCE',  'platform', 'products', 'percent', 10, null,
  now() - interval '1 day', now() + interval '1 day', 'active', 'platform', 'single_use'),
 ('PR_LIMIT', 'platform', 'products', 'percent', 10, 1,
  now() - interval '1 day', now() + interval '1 day', 'active', 'platform', 'reusable_until_expiry');

create function pr_price(p_code text, p_user uuid default 'b2b2b2b2-0000-0000-0000-000000000001')
returns jsonb language sql as $$
  select price_promo(p_code, p_user, (select j from promo_release_items), 2500, 0, now())
$$;

-- four orders, all ready to take a promo
insert into orders (id, customer_id, items_total, delivery_fee_total) values
  ('b3b3b3b3-0000-0000-0000-000000000001', 'b2b2b2b2-0000-0000-0000-000000000001', 10000, 2500),
  ('b3b3b3b3-0000-0000-0000-000000000002', 'b2b2b2b2-0000-0000-0000-000000000001', 10000, 2500),
  ('b3b3b3b3-0000-0000-0000-000000000003', 'b2b2b2b2-0000-0000-0000-000000000001', 10000, 2500),
  ('b3b3b3b3-0000-0000-0000-000000000004', 'b2b2b2b2-0000-0000-0000-000000000001', 10000, 2500);
insert into order_parts (order_id, vendor_id, flow_code, items_total)
select o, 'b1b1b1b1-0000-0000-0000-000000000001', 'delivery_platform', 10000
  from unnest(array['b3b3b3b3-0000-0000-0000-000000000001'::uuid,
                    'b3b3b3b3-0000-0000-0000-000000000002',
                    'b3b3b3b3-0000-0000-0000-000000000003',
                    'b3b3b3b3-0000-0000-0000-000000000004']) as o;

-- single use: spent while the order stands, freed when the order is cancelled
select t_assert((apply_promo_to_order('b3b3b3b3-0000-0000-0000-000000000001', 'PR_ONCE') ->> 'valid')::boolean,
  'a single-use promo applies to the first order');
select t_assert(pr_price('PR_ONCE') ->> 'error' = 'already_used',
  'the use is spent while the order stands');
select t_assert((select released_at is null from promo_uses
                  where order_id = 'b3b3b3b3-0000-0000-0000-000000000001'),
  'an order that is not cancelled keeps its use live');

update orders set derived_status = 'cancelled'
 where id = 'b3b3b3b3-0000-0000-0000-000000000001';
select t_assert((select released_at is not null from promo_uses
                  where order_id = 'b3b3b3b3-0000-0000-0000-000000000001'),
  'cancelling the order marks the use released');
select t_assert((pr_price('PR_ONCE') ->> 'valid')::boolean,
  'the code works again once its order is cancelled');
select t_assert(release_promo_uses('b3b3b3b3-0000-0000-0000-000000000001') = 0,
  'a second release frees nothing, so a double cancel cannot free two uses');
select t_assert((select count(*) from promo_uses
                  where order_id = 'b3b3b3b3-0000-0000-0000-000000000001'
                    and released_at is not null) = 1,
  'the released row stays in the table, marked');

-- a delivered order keeps its use spent
select t_assert((apply_promo_to_order('b3b3b3b3-0000-0000-0000-000000000002', 'PR_ONCE') ->> 'valid')::boolean,
  'the freed code redeems on another order');
update orders set derived_status = 'delivered'
 where id = 'b3b3b3b3-0000-0000-0000-000000000002';
select t_assert((select released_at is null from promo_uses
                  where order_id = 'b3b3b3b3-0000-0000-0000-000000000002'),
  'a delivered order keeps its use spent');
select t_assert(pr_price('PR_ONCE') ->> 'error' = 'already_used',
  'the delivered order still blocks the single-use code');

-- total_limit ignores released uses
select t_assert((apply_promo_to_order('b3b3b3b3-0000-0000-0000-000000000003', 'PR_LIMIT') ->> 'valid')::boolean,
  'a limit of one applies to the first order');
select t_assert(pr_price('PR_LIMIT') ->> 'error' = 'exhausted',
  'the limit is reached while that order stands');
update orders set derived_status = 'cancelled'
 where id = 'b3b3b3b3-0000-0000-0000-000000000003';
select t_assert((apply_promo_to_order('b3b3b3b3-0000-0000-0000-000000000004', 'PR_LIMIT') ->> 'valid')::boolean,
  'a released use stops counting against total_limit');
rollback;
