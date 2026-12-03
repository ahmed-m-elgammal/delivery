-- review round 5 (PR #11, item 18): every invalid price_promo response has
-- the same shape, so a client cannot probe which codes exist
insert into auth.users (id) values
  ('8f200000-0000-4000-8000-000000000001');
insert into users (id, auth_provider) values
  ('8f200000-0000-4000-8000-000000000001', 'google');
insert into promos (id, code, source, applies_to, discount_type, value,
                    reuse_mode, total_limit, starts_at, expires_at, status, funded_by)
values
  ('8f200000-0000-4000-8000-000000000010', 'GONE18', 'platform', 'products',
   'percent', 10, 'reusable_until_expiry', null,
   now() - interval '2 days', now() - interval '1 day', 'active', 'platform'),
  ('8f200000-0000-4000-8000-000000000011', 'ONCE18', 'platform', 'products',
   'percent', 10, 'single_use', null,
   now() - interval '1 day', now() + interval '1 day', 'active', 'platform'),
  ('8f200000-0000-4000-8000-000000000012', 'FULL18', 'platform', 'products',
   'percent', 10, 'reusable_until_expiry', 1,
   now() - interval '1 day', now() + interval '1 day', 'active', 'platform');
insert into orders (id, customer_id) values
  ('8f200000-0000-4000-8000-000000000020', '8f200000-0000-4000-8000-000000000001');
insert into promo_uses (promo_id, user_id, order_id, amount) values
  ('8f200000-0000-4000-8000-000000000011', '8f200000-0000-4000-8000-000000000001',
   '8f200000-0000-4000-8000-000000000020', 100),
  ('8f200000-0000-4000-8000-000000000012', '8f200000-0000-4000-8000-000000000001',
   '8f200000-0000-4000-8000-000000000020', 100);

-- not_found: no such code
select t_assert((select price_promo('NOPE', '8f200000-0000-4000-8000-000000000001',
                                    '[]'::jsonb, 0)) =
  '{"valid": false, "error": "not_found"}'::jsonb,
  'not_found carries nothing but the error key');
-- not_in_period
select t_assert((select price_promo('GONE18', '8f200000-0000-4000-8000-000000000001',
                                    '[]'::jsonb, 0)) =
  '{"valid": false, "error": "not_in_period"}'::jsonb,
  'not_in_period leaks no promo_id');
-- already_used
select t_assert((select price_promo('ONCE18', '8f200000-0000-4000-8000-000000000001',
                                    '[]'::jsonb, 0)) =
  '{"valid": false, "error": "already_used"}'::jsonb,
  'already_used leaks no promo_id');
-- exhausted
select t_assert((select price_promo('FULL18', '8f200000-0000-4000-8000-000000000001',
                                    '[]'::jsonb, 0)) =
  '{"valid": false, "error": "exhausted"}'::jsonb,
  'exhausted leaks no promo_id');
