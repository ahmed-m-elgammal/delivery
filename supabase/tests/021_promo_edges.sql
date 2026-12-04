-- Extra edge and negative tests: promos (rules-v1 section 2). Rolls back.
begin;
insert into vendors (id, type_code, slug, name, status) values
  ('a1a1a1a1-0000-0000-0000-000000000001', 'market', 'pe-market', '{"en": "M"}', 'active'),
  ('a1a1a1a1-0000-0000-0000-000000000002', 'store', 'pe-store', '{"en": "S"}', 'active');
insert into auth.users (id) values ('a2a2a2a2-0000-0000-0000-000000000001'), ('a2a2a2a2-0000-0000-0000-000000000002');
insert into users (id, auth_provider) values
  ('a2a2a2a2-0000-0000-0000-000000000001', 'google'), ('a2a2a2a2-0000-0000-0000-000000000002', 'google');

-- named promo_items, not items: a temp table called items shadows public.items
-- for every later file when the runner uses one session (supabase test runner)
create temp table promo_items(j jsonb);
insert into promo_items values ('[{"vendor_id":"a1a1a1a1-0000-0000-0000-000000000001","line_total":10000}]');

-- helper: one promo per case
insert into promos (code, source, applies_to, discount_type, value, max_discount, total_limit, starts_at, expires_at, status, funded_by, reuse_mode) values
 ('P_ACTIVE',  'platform','products','percent',10,null,null, now()-interval '1 day', now()+interval '1 day','active','platform','single_use'),
 ('P_DRAFT',   'platform','products','percent',10,null,null, now()-interval '1 day', now()+interval '1 day','draft','platform','single_use'),
 ('P_PENDING', 'platform','products','percent',10,null,null, now()-interval '1 day', now()+interval '1 day','pending','platform','single_use'),
 ('P_REJECTED','platform','products','percent',10,null,null, now()-interval '1 day', now()+interval '1 day','rejected','platform','single_use'),
 ('P_EXPIREDST','platform','products','percent',10,null,null, now()-interval '1 day', now()+interval '1 day','expired','platform','single_use'),
 ('P_PAST',    'platform','products','percent',10,null,null, now()-interval '3 day', now()-interval '1 day','active','platform','single_use'),
 ('P_FUTURE',  'platform','products','percent',10,null,null, now()+interval '1 day', now()+interval '3 day','active','platform','single_use'),
 ('P_FULL',    'platform','both','percent',100,null,null, now()-interval '1 day', now()+interval '1 day','active','platform','single_use'),
 ('P_CAP',     'platform','products','percent',50,1000,null, now()-interval '1 day', now()+interval '1 day','active','platform','single_use'),
 ('P_LIM2',    'platform','products','percent',10,null,2, now()-interval '1 day', now()+interval '1 day','active','platform','reusable_until_expiry'),
 ('P_REUSE',   'platform','products','percent',10,null,null, now()-interval '1 day', now()+interval '1 day','active','platform','reusable_until_expiry'),
 ('P_FIXDLV',  'platform','delivery_fee','fixed',9999,null,null, now()-interval '1 day', now()+interval '1 day','active','platform','single_use'),
 ('P_FREE',    'platform','delivery_fee','free_delivery',null,null,null, now()-interval '1 day', now()+interval '1 day','active','platform','single_use'),
 ('P_ZERO',    'platform','products','percent',0,null,null, now()-interval '1 day', now()+interval '1 day','active','platform','single_use');
insert into promos (code, source, vendor_id, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
 values ('P_VEND2','vendor','a1a1a1a1-0000-0000-0000-000000000002','products','percent',50, now()-interval '1 day', now()+interval '1 day','active','vendor');

create function pp(p_code text, p_fee bigint default 2500, p_vd bigint default 0, p_user uuid default 'a2a2a2a2-0000-0000-0000-000000000001', p_now timestamptz default now())
returns jsonb language sql as $$ select price_promo(p_code, p_user, (select j from promo_items), p_fee, p_vd, p_now) $$;

-- invalid codes and statuses never discount
select t_assert(pp('NOPE') ->> 'error' = 'not_found', 'unknown code');
select t_assert(pp('') ->> 'error' = 'not_found', 'empty code');
select t_assert(pp('P_DRAFT') ->> 'error' = 'not_found', 'draft promo not usable');
select t_assert(pp('P_PENDING') ->> 'error' = 'not_found', 'pending promo not usable (needs admin approval)');
select t_assert(pp('P_REJECTED') ->> 'error' = 'not_found', 'rejected promo not usable');
select t_assert(pp('P_EXPIREDST') ->> 'error' = 'not_found', 'expired status not usable');
select t_assert(pp('P_PAST') ->> 'error' = 'not_in_period', 'ended promo');
select t_assert(pp('P_FUTURE') ->> 'error' = 'not_in_period', 'not yet started promo');
-- whitespace around a code is not trimmed server-side (unspecified in rules, reported)

-- period boundaries: start inclusive, end exclusive
select t_assert((pp('P_ACTIVE', 2500, 0, 'a2a2a2a2-0000-0000-0000-000000000001',
  (select starts_at from promos where code = 'P_ACTIVE')) ->> 'valid')::boolean, 'valid exactly at start');
select t_assert(pp('P_ACTIVE', 2500, 0, 'a2a2a2a2-0000-0000-0000-000000000001',
  (select expires_at from promos where code = 'P_ACTIVE')) ->> 'error' = 'not_in_period', 'invalid exactly at end');

-- never below zero (Q55)
select t_assert((pp('P_FULL') ->> 'discount_products')::bigint = 10000 and (pp('P_FULL') ->> 'discount_delivery')::bigint = 2500,
  '100 percent both: whole items and whole fee, no more');
select t_assert((pp('P_FULL', 2500, 99999) ->> 'discount_products')::bigint = 0,
  'vendor discount larger than items: promo base clamps to zero');
select t_assert((pp('P_FIXDLV') ->> 'discount_delivery')::bigint = 2500, 'fixed delivery promo clamps at the fee');
select t_assert((pp('P_FREE', 0) ->> 'discount_delivery')::bigint = 0, 'free delivery on a zero fee gives zero');
select t_assert((pp('P_FREE') ->> 'discount_products')::bigint = 0, 'free delivery never touches products');
select t_assert((pp('P_ZERO') ->> 'discount_total')::bigint = 0 and (pp('P_ZERO') ->> 'valid')::boolean, 'zero percent is valid and discounts nothing');

-- max discount cap (Q54): 50% of 10000 = 5000, capped at 1000
select t_assert((pp('P_CAP') ->> 'discount_total')::bigint = 1000, 'max discount caps the total');
select t_assert((pp('P_CAP', 2500, 9500) ->> 'discount_total')::bigint = 250, 'cap not hit when the discount is smaller: 50% of 500');

-- vendor promo only for its own vendor: cart has no items of vendor 2
select t_assert((pp('P_VEND2') ->> 'discount_products')::bigint = 0, 'vendor promo with no items of that vendor discounts nothing');
select t_assert(pp('P_VEND2') ->> 'funded_by' = 'vendor', 'vendor promo funded by the vendor (Q8)');
select t_assert(pp('P_ACTIVE') ->> 'funded_by' = 'platform', 'platform promo funded by the platform (Q8)');

-- rounding of percent: nearest half up. 10% of 1005 = 100.5 -> 101
update promo_items set j = '[{"vendor_id":"a1a1a1a1-0000-0000-0000-000000000001","line_total":1005}]';
select t_assert((pp('P_ACTIVE') ->> 'discount_products')::bigint = 101, 'percent rounds half up');
update promo_items set j = '[{"vendor_id":"a1a1a1a1-0000-0000-0000-000000000001","line_total":10000}]';

-- single use per customer; other customers unaffected
insert into orders (id, customer_id) values ('a3a3a3a3-0000-0000-0000-000000000001', 'a2a2a2a2-0000-0000-0000-000000000001');
insert into promo_uses (promo_id, user_id, order_id, amount)
  select id, 'a2a2a2a2-0000-0000-0000-000000000001', 'a3a3a3a3-0000-0000-0000-000000000001', 1000 from promos where code = 'P_ACTIVE';
select t_assert(pp('P_ACTIVE') ->> 'error' = 'already_used', 'single use blocks the same customer');
select t_assert((pp('P_ACTIVE', 2500, 0, 'a2a2a2a2-0000-0000-0000-000000000002') ->> 'valid')::boolean, 'single use does not block another customer');

-- reusable until expiry: same customer many times
insert into promo_uses (promo_id, user_id, order_id, amount)
  select id, 'a2a2a2a2-0000-0000-0000-000000000001', 'a3a3a3a3-0000-0000-0000-000000000001', 1000 from promos where code = 'P_REUSE';
select t_assert((pp('P_REUSE') ->> 'valid')::boolean, 'reusable promo stays valid after a use');

-- total limit (Q54): limit 2, two uses by different customers exhaust it
insert into orders (id, customer_id) values ('a3a3a3a3-0000-0000-0000-000000000002', 'a2a2a2a2-0000-0000-0000-000000000002');
insert into promo_uses (promo_id, user_id, order_id, amount)
  select id, 'a2a2a2a2-0000-0000-0000-000000000001', 'a3a3a3a3-0000-0000-0000-000000000001', 1 from promos where code = 'P_LIM2';
select t_assert((pp('P_LIM2') ->> 'valid')::boolean, 'limit 2, one use: still valid');
insert into promo_uses (promo_id, user_id, order_id, amount)
  select id, 'a2a2a2a2-0000-0000-0000-000000000002', 'a3a3a3a3-0000-0000-0000-000000000002', 1 from promos where code = 'P_LIM2';
select t_assert(pp('P_LIM2') ->> 'error' = 'exhausted', 'limit 2, two uses: exhausted');

-- uniqueness: one use row per promo and order; promo codes are unique ignoring case
do $$ begin
  begin
    insert into promo_uses (promo_id, user_id, order_id, amount)
      select id, 'a2a2a2a2-0000-0000-0000-000000000001', 'a3a3a3a3-0000-0000-0000-000000000001', 1 from promos where code = 'P_LIM2';
    raise exception 'NOT RAISED';
  exception when unique_violation then null; end;
end $$;
do $$ begin
  begin
    insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, funded_by)
      values ('p_active','platform','products','percent',5, now(), now()+interval '1 day','platform');
    raise exception 'NOT RAISED';
  exception when unique_violation then null; end;
end $$;
-- constraints: vendor promo needs a vendor; funded_by must match the source
do $$ begin
  begin
    insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, funded_by)
      values ('BAD1','vendor','products','percent',5, now(), now()+interval '1 day','vendor');
    raise exception 'NOT RAISED';
  exception when check_violation then null; end;
  begin
    insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, funded_by)
      values ('BAD2','platform','products','percent',5, now(), now()+interval '1 day','vendor');
    raise exception 'NOT RAISED';
  exception when check_violation then null; end;
end $$;
drop table if exists promo_items;
rollback;
