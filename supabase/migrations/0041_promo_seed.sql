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

insert into promos (code, source, applies_to, discount_type, value, max_discount,
                    total_limit, starts_at, expires_at, status, funded_by, reuse_mode)
select 'WELCOME10', 'platform', 'products', 'percent', 10, 5000,
       null, now(), now() + interval '90 days', 'active', 'platform', 'single_use'
 where not exists (select 1 from promos where upper(code) = 'WELCOME10');

insert into promos (code, source, applies_to, discount_type, value, max_discount,
                    total_limit, starts_at, expires_at, status, funded_by, reuse_mode)
select 'FREEDEL', 'platform', 'delivery_fee', 'free_delivery', null, null,
       null, now(), now() + interval '30 days', 'active', 'platform', 'reusable_until_expiry'
 where not exists (select 1 from promos where upper(code) = 'FREEDEL');
