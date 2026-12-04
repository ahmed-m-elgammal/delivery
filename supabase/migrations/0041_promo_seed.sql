-- 0041: the two launch promo codes, so a fresh database has something a
-- customer can type at checkout.
--
-- MY PICK (agent, 4 Dec 06:14): the codes and their values below are a
-- starting set, not Ali's numbers. Ali sets real values in the dashboard;
-- these rows are here so the promo field has something to validate against
-- and so a demo can place an order with a code. Recorded in the decisions
-- log for him to confirm or replace.
--
-- Platform promos only: a vendor promo needs Ali's approval before it goes
-- live (rules-v1 section 2), so seeding one would bypass that gate.
--
-- Applyable twice (main, 4 Dec 07:01): each insert is guarded by the unique
-- index promos_code_unique on upper(code) with on conflict do nothing, so a
-- database where 0041 already ran, or where someone created WELCOME10 by
-- hand, keeps its row and the migration still succeeds. A seed that cannot be
-- applied twice is a seed that fails on the environment that matters.

insert into promos (code, source, applies_to, discount_type, value, max_discount,
                    total_limit, starts_at, expires_at, status, funded_by, reuse_mode)
select 'WELCOME10', 'platform', 'products', 'percent', 10, 5000,
       null, now(), now() + interval '90 days', 'active', 'platform', 'single_use'
on conflict (upper(code)) do nothing;

insert into promos (code, source, applies_to, discount_type, value, max_discount,
                    total_limit, starts_at, expires_at, status, funded_by, reuse_mode)
select 'FREEDEL', 'platform', 'delivery_fee', 'free_delivery', null, null,
       null, now(), now() + interval '30 days', 'active', 'platform', 'reusable_until_expiry'
on conflict (upper(code)) do nothing;
