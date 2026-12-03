-- review items 5 and 10: security definer, atomic redemption, fixed-both cap
insert into auth.users (id) values
  ('8fa00000-0000-4000-8000-000000000001'),
  ('8fa00000-0000-4000-8000-000000000002');
insert into users (id, auth_provider) values
  ('8fa00000-0000-4000-8000-000000000001', 'google'),
  ('8fa00000-0000-4000-8000-000000000002', 'google');

-- fixed promo on both: products first, remainder to the fee, capped at value
insert into promos (id, code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('8fa00000-0000-4000-8000-000000000010', 'FIX1000', 'platform', 'both', 'fixed', 1000,
        now() - interval '1 day', now() + interval '1 day', 'active', 'platform');
select t_assert((price_promo('FIX1000', '8fa00000-0000-4000-8000-000000000001',
  '[]', 2000) ->> 'discount_total')::bigint = 1000,
  'fixed both caps the total discount at the promo value');
select t_assert((price_promo('FIX1000', '8fa00000-0000-4000-8000-000000000001',
  '[{"vendor_id": null, "line_total": 4000}]', 2000) ->> 'discount_products')::bigint = 1000,
  'fixed both discounts products first');
select t_assert((price_promo('FIX1000', '8fa00000-0000-4000-8000-000000000001',
  '[{"vendor_id": null, "line_total": 600}]', 2000) ->> 'discount_delivery')::bigint = 400,
  'fixed both sends only the remainder to the fee');

-- redeem_promo enforces single_use and total_limit under a row lock
insert into promos (id, code, source, applies_to, discount_type, value, total_limit, starts_at, expires_at, status, funded_by)
values ('8fa00000-0000-4000-8000-000000000011', 'ONCE', 'platform', 'products', 'percent', 10, 2,
        now() - interval '1 day', now() + interval '1 day', 'active', 'platform');
insert into orders (id, customer_id) values
  ('8fa00000-0000-4000-8000-000000000020', '8fa00000-0000-4000-8000-000000000001'),
  ('8fa00000-0000-4000-8000-000000000021', '8fa00000-0000-4000-8000-000000000001'),
  ('8fa00000-0000-4000-8000-000000000022', '8fa00000-0000-4000-8000-000000000002');

select redeem_promo('8fa00000-0000-4000-8000-000000000011',
  '8fa00000-0000-4000-8000-000000000001', '8fa00000-0000-4000-8000-000000000020', 500);
select t_assert(exists (select 1 from promo_uses
   where promo_id = '8fa00000-0000-4000-8000-000000000011'),
  'redeem records the use');

do $$
begin
  begin
    perform redeem_promo('8fa00000-0000-4000-8000-000000000011',
      '8fa00000-0000-4000-8000-000000000001', '8fa00000-0000-4000-8000-000000000021', 500);
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: single-use second redemption must raise';
end $$;

-- a different user can still redeem, then the total limit bites
select redeem_promo('8fa00000-0000-4000-8000-000000000011',
  '8fa00000-0000-4000-8000-000000000002', '8fa00000-0000-4000-8000-000000000022', 500);
do $$
begin
  begin
    perform redeem_promo('8fa00000-0000-4000-8000-000000000011',
      '8fa00000-0000-4000-8000-000000000002', '8fa00000-0000-4000-8000-000000000022', 500);
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: redemption past the total limit must raise';
end $$;

-- an inactive promo cannot be redeemed
insert into promos (id, code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('8fa00000-0000-4000-8000-000000000012', 'DRAFT1', 'platform', 'products', 'percent', 10,
        now() - interval '1 day', now() + interval '1 day', 'draft', 'platform');
do $$
begin
  begin
    perform redeem_promo('8fa00000-0000-4000-8000-000000000012',
      '8fa00000-0000-4000-8000-000000000001', '8fa00000-0000-4000-8000-000000000020', 500);
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: redeeming a draft promo must raise';
end $$;

-- odd max_discount: products keep their rounded value, the fee gets the
-- remainder, the cap is never exceeded by a piaster (review P1)
insert into promos (code, source, applies_to, discount_type, value, max_discount, starts_at, expires_at, status, funded_by)
values ('ODDMAX', 'platform', 'both', 'percent', 50, 999,
        now() - interval '1 day', now() + interval '1 day', 'active', 'platform');
select t_assert((price_promo('ODDMAX', '8fa00000-0000-4000-8000-000000000002',
  '[{"vendor_id": null, "line_total": 1700}]', 700) ->> 'discount_total')::bigint = 999,
  'odd max discount caps exactly, no rounding overshoot');
select t_assert((price_promo('ODDMAX', '8fa00000-0000-4000-8000-000000000002',
  '[{"vendor_id": null, "line_total": 1700}]', 700) ->> 'discount_products')::bigint = 850,
  'products keep their rounded value under the cap');

-- pricing and redemption run as the owner so use counts see every row
select t_assert((select prosecdef from pg_proc where proname = 'price_promo'
   and pronamespace = 'public'::regnamespace limit 1),
  'price_promo is security definer');
select t_assert((select prosecdef from pg_proc where proname = 'redeem_promo'
   and pronamespace = 'public'::regnamespace limit 1),
  'redeem_promo is security definer');
