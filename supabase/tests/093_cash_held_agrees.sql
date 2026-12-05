-- 0097 + 0059: a rider owes one quantity, and the two functions that answer for
-- it must keep agreeing.
--
-- admin_settle caps a handover at money_balance, which sums every entry on the
-- rider account. rider_cash_held sums the three types that move cash in a
-- rider's hand. Today those are the same rows: the only writers of a rider
-- entry are cash_collected and rider_earning (0015, 0020, 0024, 0028), and
-- settlement is written by admin_settle itself (0059:196). adjustment has no
-- writer at all in the migrations (0097:17), and the refusal types and
-- platform_fee/promo_cost land on the customer and platform accounts.
--
-- So the equality holds because no writer exists, not because the writers are
-- constrained: a fact about today's code rather than about the schema. That is
-- exactly why it is pinned here.
-- If anyone ever writes a new entry type to a rider account, the cap silently
-- changes what "owed" means and one of these assertions fails instead.
--
-- Ids use the fe59 prefix. Rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe590000-0000-4000-8000-000000000001'),
  ('fe590000-0000-4000-8000-000000000002'),
  ('fe590000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe590000-0000-4000-8000-000000000001', 'google', true, 'Admin 93', 'admin93@test.example'),
  ('fe590000-0000-4000-8000-000000000002', 'google', true, 'Rider 93', 'rider93@test.example'),
  ('fe590000-0000-4000-8000-000000000003', 'google', true, 'Rider 93b', 'rider93b@test.example');
insert into user_roles (user_id, role, status) values
  ('fe590000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fe590000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fe590000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values
  ('fe590000-0000-4000-8000-000000000002'),
  ('fe590000-0000-4000-8000-000000000003');
insert into vendors (id, type_code, slug, name, status) values
  ('fe591000-0000-4000-8000-00000000000a', 'restaurant', 'ch93-a', '{"ar": "أ", "en": "A"}', 'active');

-- one delivered order: 22500 collected at the door, his cut 2000
insert into ledger_entries (account_type, account_id, entry_type, amount, created_by) values
  ('rider', 'fe590000-0000-4000-8000-000000000002', 'cash_collected', 22500,
   'fe590000-0000-4000-8000-000000000001'),
  ('rider', 'fe590000-0000-4000-8000-000000000002', 'rider_earning', -2000,
   'fe590000-0000-4000-8000-000000000001');

select t_assert(money_balance('rider', 'fe590000-0000-4000-8000-000000000002')
              = rider_cash_held('fe590000-0000-4000-8000-000000000002'),
  'with only cash entries, the balance and the cash in hand are one number');
select t_assert(rider_cash_held('fe590000-0000-4000-8000-000000000002') = 20500,
  'he owes what he collected minus his cut');

-- money on another account moves neither figure
insert into ledger_entries (account_type, account_id, entry_type, amount, created_by) values
  ('vendor', 'fe591000-0000-4000-8000-00000000000a', 'adjustment', -500,
   'fe590000-0000-4000-8000-000000000001');
select t_assert(rider_cash_held('fe590000-0000-4000-8000-000000000002') = 20500,
  'a vendor correction does not touch the rider');
select t_assert(money_balance('rider', 'fe590000-0000-4000-8000-000000000002') = 20500,
  'and the rider balance is still the same number');

-- the cap on a handover is that same figure: one over is refused, the figure is accepted
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe590000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select admin_settle('rider', 'fe590000-0000-4000-8000-000000000002', 20501)$q$)
  = 'admin_money:exceeds_balance', 'a handover of one piaster more than he holds is refused');
select t_assert(t_ms($q$select admin_settle('rider', 'fe590000-0000-4000-8000-000000000002', 20500)$q$) = 'ok',
  'a handover of exactly what he holds is accepted');
reset role;

select t_assert(rider_cash_held('fe590000-0000-4000-8000-000000000002') = 0,
  'after the handover he holds no cash');
select t_assert(money_balance('rider', 'fe590000-0000-4000-8000-000000000002') = 0,
  'and his balance is zero too, so both doors into a deletion let him through');

-- a rider whose cut is larger than the cash he collected: the company owes him.
-- 0103 added the direction that pays him, so this is the case that changed with
-- it: a handover is still refused (admin_settle records money in and nothing
-- else), and admin_payout now walks the same two figures back to zero.
insert into ledger_entries (account_type, account_id, entry_type, amount, created_by) values
  ('rider', 'fe590000-0000-4000-8000-000000000003', 'rider_earning', -2000,
   'fe590000-0000-4000-8000-000000000001');
select t_assert(money_balance('rider', 'fe590000-0000-4000-8000-000000000003')
              = rider_cash_held('fe590000-0000-4000-8000-000000000003'),
  'a negative balance is still one number on both sides');
select t_assert(rider_cash_held('fe590000-0000-4000-8000-000000000003') = -2000,
  'he owes nothing and the company owes him his cut');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe590000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select admin_settle('rider', 'fe590000-0000-4000-8000-000000000003', 1)$q$)
  = 'admin_money:exceeds_balance', 'he cannot hand over cash he does not hold');
select t_assert(t_ms($q$select admin_payout('fe590000-0000-4000-8000-000000000003', 2001, 'cash')$q$)
  = 'admin_money:exceeds_balance', 'a payout of one piaster more than the company owes is refused');
select t_assert(t_ms($q$select admin_payout('fe590000-0000-4000-8000-000000000003', 2000, 'cash')$q$) = 'ok',
  'the company can pay him what it owes');
reset role;
select t_assert(money_balance('rider', 'fe590000-0000-4000-8000-000000000003') = 0,
  'after the payout his balance is zero');
select t_assert(rider_cash_held('fe590000-0000-4000-8000-000000000003') = 0,
  'and the cash in hand reads zero too, so the two figures still agree');

-- NEGATIVE CONTROL, and the reason this guard is real: the equality above
-- holds because no code writes a fourth entry type to a rider account, not
-- because the two functions are defined to agree. Give the rider one entry of a
-- type nothing writes today (adjustment has no writer at all, 0097:17) and the
-- two figures must part company. If this assertion ever stops
-- holding, one of the two functions is not computing what its name says, and the
-- guard above is testing nothing.
insert into ledger_entries (account_type, account_id, entry_type, amount, created_by) values
  ('rider', 'fe590000-0000-4000-8000-000000000002', 'adjustment', 500,
   'fe590000-0000-4000-8000-000000000001');
select t_assert(money_balance('rider', 'fe590000-0000-4000-8000-000000000002')
             <> rider_cash_held('fe590000-0000-4000-8000-000000000002'),
  'a non-cash entry on the rider account makes the balance and the cash in hand disagree');
select t_assert(money_balance('rider', 'fe590000-0000-4000-8000-000000000002') = 500,
  'the balance sees the adjustment');
select t_assert(rider_cash_held('fe590000-0000-4000-8000-000000000002') = 0,
  'the cash in hand does not');

rollback;
