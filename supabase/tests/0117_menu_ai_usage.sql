-- 0117: the spend ledger is keyed on auth.uid(), so the account a reservation
-- is charged to is the signed-in user and not the restaurant they work for.
-- The gateway sent the restaurant id, the guard refused it with 42501, and
-- every upload answered 502 budget_unavailable. This pins the contract from the
-- database's side: the restaurant id is refused, the user id is accepted, and a
-- refusal leaves no row behind - the guard raises before the insert, and the
-- helper's exception block rolls the statement back either way. Authenticated
-- role, rolls back.
reset role;
begin;

create or replace function t_fails_0117(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_0117(text, text) to authenticated, anon;

-- The signed-in user and the restaurant they work for are two ids. The user id
-- is what auth.uid() answers; the restaurant id is what the gateway used to send.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"11711111-1111-4111-8111-111111111111"}', false);

select t_assert(t_fails_0117($q$select * from menu_ai_reserve('117aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'::uuid, '2026-12-07'::date, 360, 4000)$q$, '42501'),
  'a reservation charged to the restaurant id is refused');
select t_assert(t_fails_0117($q$select menu_ai_refine('117aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'::uuid, '2026-12-07'::date, 360, 6.513)$q$, '42501'),
  'a refinement charged to the restaurant id is refused');
select t_assert(t_fails_0117($q$select * from menu_ai_reserve('11722222-2222-4222-8222-222222222222'::uuid, '2026-12-07'::date, 360, 4000)$q$, '42501'),
  'a reservation charged to another user is refused');
-- The three accounts this file names - the restaurant id, another user, and the
-- signed-in user below - hold no ledger row. A refusal cannot leave one for any
-- account: the guard raises before the insert, and t_fails_0117's exception block
-- rolls the statement back, so this line is a backstop against a guard that stops
-- raising rather than the proof that it refuses. It counts these three accounts
-- and not the table, because the table is shared on the project - a vendor's real
-- call or a seed leaves rows for other accounts and other days, and the suite
-- does not own the database's contents.
reset role;
select t_assert((select count(*) from menu_ai_usage
  where account_id in ('117aaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'::uuid,
    '11722222-2222-4222-8222-222222222222'::uuid,
    '11711111-1111-4111-8111-111111111111'::uuid)) = 0,
  'the refusals wrote no ledger row');

-- What a row left behind would look like, over the whole table. The migration
-- lets reserved_neurons run ahead of spent_neurons while a call is in flight and
-- only menu_ai_refine brings them level, so a row still ahead an hour later is a
-- call that reserved and never refined: the day over-counted on purpose, and the
-- one failure this ledger can leave standing. Benign rows cannot fail this, and a
-- stuck reservation anywhere on the project fails it.
select t_assert((select count(*) from menu_ai_usage
  where reserved_neurons > spent_neurons and updated_at < now() - interval '1 hour') = 0,
  'no reservation is still standing an hour after it was made');

-- The user id is the account: the worst case is reserved, the row is the user's,
-- and the refinement replaces the reservation with what the call cost.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"11711111-1111-4111-8111-111111111111"}', false);
select t_assert((select allowed from menu_ai_reserve('11711111-1111-4111-8111-111111111111'::uuid, '2026-12-07'::date, 360, 4000)),
  'the signed-in user reserves the worst case for a dense page');
select t_assert((select reserved_neurons from menu_ai_usage where account_id = '11711111-1111-4111-8111-111111111111' and day = '2026-12-07') = 360,
  'the ledger row is the user''s and holds the reserved worst case');
select menu_ai_refine('11711111-1111-4111-8111-111111111111'::uuid, '2026-12-07'::date, 360, 124.338);
select t_assert((select reserved_neurons || '/' || spent_neurons from menu_ai_usage where account_id = '11711111-1111-4111-8111-111111111111' and day = '2026-12-07') = '124.338/124.338',
  'the refinement replaces the worst case with the measured cost');
reset role;

-- The ceiling still holds on the user's own row: a reservation that would pass
-- the day's allowance is refused before the model is called.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"11711111-1111-4111-8111-111111111111"}', false);
select t_assert((select not allowed from menu_ai_reserve('11711111-1111-4111-8111-111111111111'::uuid, '2026-12-07'::date, 4000, 4000)),
  'a reservation that would pass the ceiling is refused');
select t_assert((select reserved_neurons from menu_ai_usage where account_id = '11711111-1111-4111-8111-111111111111' and day = '2026-12-07') = 124.338,
  'the refused reservation left the exposure where it was');
reset role;

-- With no signed-in user at all the guard refuses on auth.uid() being null, and
-- 007z's grant to anon is what makes that guard the only thing standing there.
reset role;
reset request.jwt.claims;
reset request.jwt.claim.sub;
set role anon;
select t_assert(t_fails_0117($q$select * from menu_ai_reserve('11711111-1111-4111-8111-111111111111'::uuid, '2026-12-07'::date, 360, 4000)$q$, '42501'),
  'anon cannot reserve');
select t_assert(t_fails_0117($q$select menu_ai_refine('11711111-1111-4111-8111-111111111111'::uuid, '2026-12-07'::date, 360, 6.513)$q$, '42501'),
  'anon cannot refine');
reset role;

rollback;
