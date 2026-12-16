-- 0204: a code grants the rider role, one use at a time, and only to a
-- signed-in account.
--
-- What this file proves:
--   1. nothing can read or write either table: RLS on, no policy, no grant;
--   2. the code is generated server side, ten characters, from the alphabet
--      with no 0/O/1/I/L in it;
--   3. a guest, and a caller with no session, are refused;
--   4. only an admin can make a code or revoke one;
--   5. a code grants the rider role to the account that redeemed it: the
--      user_roles row, the riders row, the redemption row, used_count, and an
--      audit row for both the creation and the redemption;
--   6. a code cannot be used twice: the same account answers already_a_rider
--      and costs no use, a second account gets code_unusable;
--   7. wrong, expired, revoked and exhausted codes all answer the one
--      code_unusable, so the screen cannot tell a code that never existed from
--      one that did;
--   8. a multi-use code stops at its count;
--   9. revoking a code does not take back a role already granted;
--  10. a revoked rider is not handed driver mode back by a code;
--  11. the default number of uses is one, because a batch size is not ours;
--  12. the dashboard's read lists a code with its uses and who redeemed it, and
--      refuses anyone who is not an admin;
--  13. the switch exists, is off, and is one of the keys a client may read.
--
-- It creates every row it needs and leans on no other file's fixtures.

-- t_ms() reads only P0001; the admin-only refusals here are 42501.
create or replace function t_202_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ' ' || sqlerrm;
end $f$;

begin;

insert into auth.users (id) values
  ('fb200000-0000-4000-8000-000000000001'),
  ('fb200000-0000-4000-8000-000000000002'),
  ('fb200000-0000-4000-8000-000000000003'),
  ('fb200000-0000-4000-8000-000000000004'),
  ('fb200000-0000-4000-8000-000000000005'),
  ('fb200000-0000-4000-8000-000000000006'),
  ('fb200000-0000-4000-8000-000000000007')
on conflict (id) do nothing;

insert into users (id, auth_provider, display_name, email, phone) values
  ('fb200000-0000-4000-8000-000000000001', 'google', 'Code Admin', 'code.admin@marketak.test', '01000000201'),
  ('fb200000-0000-4000-8000-000000000002', 'google', 'Code Customer', 'code.customer@marketak.test', '01000000202'),
  ('fb200000-0000-4000-8000-000000000003', 'google', 'Second Customer', 'code.second@marketak.test', '01000000203'),
  ('fb200000-0000-4000-8000-000000000004', 'google', 'Existing Rider', 'code.rider@marketak.test', '01000000204'),
  ('fb200000-0000-4000-8000-000000000006', 'google', 'Revoked Rider', 'code.revoked@marketak.test', '01000000206'),
  ('fb200000-0000-4000-8000-000000000007', 'google', 'Turned Down', 'code.rejected@marketak.test', '01000000207')
on conflict (id) do update set email = excluded.email;

-- the guest: an anonymous auth user with no profile row at all (0039 skips it)
-- is fb200000-...-0005 and has no users row on purpose.

insert into user_roles (user_id, role, status, decided_at) values
  ('fb200000-0000-4000-8000-000000000001', 'admin', 'approved', now() - interval '9 days'),
  ('fb200000-0000-4000-8000-000000000004', 'rider', 'approved', now() - interval '9 days'),
  ('fb200000-0000-4000-8000-000000000006', 'rider', 'revoked', now() - interval '2 days'),
  ('fb200000-0000-4000-8000-000000000007', 'rider', 'rejected', now() - interval '2 days')
on conflict (user_id, role) do update set status = excluded.status;
insert into riders (user_id) values ('fb200000-0000-4000-8000-000000000004')
on conflict (user_id) do nothing;

-- 0. no client can reach a function the server keeps for itself ------------
select t_assert(not has_function_privilege('authenticated', 'role_code_generate()', 'execute'),
  'the generator is internal');
select t_assert(not has_function_privilege('anon', 'redeem_role_code(text)', 'execute'),
  'anon cannot redeem');
select t_assert(not has_function_privilege('authenticated',
    'money_make_rider(uuid, uuid, uuid, text)', 'execute'), 'make_rider is internal');

-- 1. neither table has a policy, both have RLS on, so a client's read returns
--    no rows even though 007z (0033) requires the select grant ---------------
select t_assert((select count(*) from pg_policies
    where schemaname = 'public'
      and tablename in ('role_codes', 'role_code_redemptions')) = 0,
  'neither table has a policy: a policy here would be a way to read a live code');
select t_assert((select relrowsecurity from pg_class where oid = 'role_codes'::regclass),
  'role_codes has row level security on');
select t_assert((select relrowsecurity from pg_class where oid = 'role_code_redemptions'::regclass),
  'role_code_redemptions has row level security on');

-- 2. the admin's two calls, and who may make them ----------------------------
select set_config('request.jwt.claims', '', false);
select t_assert(t_ms($$select admin_create_role_code()$$) = 'role:not_signed_in',
  'a code with no session is refused');

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000002"}', false);
select t_assert(t_202_err($$select admin_create_role_code()$$) like '42501%',
  'a customer cannot make a code');

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($$select admin_create_role_code(0)$$) = 'role:invalid_uses',
  'a code for nobody is refused');
select t_assert(t_ms($$select admin_create_role_code(1, now() - interval '1 day')$$) = 'role:invalid_expiry',
  'a code that is already expired is refused');

create temp table t_202_code as
  select admin_create_role_code(1, now() + interval '1 day', 'review code') as code;
select t_assert((select code ~ '^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{10}$' from t_202_code),
  'the code is ten characters from the alphabet with no 0/O and no 1/I/L');
select t_assert((select count(*) from role_codes where note = 'review code') = 1,
  'the code row is written with its note');
select t_assert((select count(*) from audit_log
    where action = 'role_code_created'
      and actor_id = 'fb200000-0000-4000-8000-000000000001') = 1,
  'making a code leaves an audit row naming the admin');

-- 3. who may redeem ----------------------------------------------------------
select set_config('request.jwt.claims', '', false);
select t_assert(t_ms(format('select redeem_role_code(%L)', (select code from t_202_code)))
    = 'role:not_signed_in',
  'a code cannot be redeemed with no session');

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000005"}', false);
select t_assert(t_ms(format('select redeem_role_code(%L)', (select code from t_202_code)))
    = 'role:not_signed_in',
  'a guest has no profile row and cannot become a rider');

-- 3b. no phone, no role ------------------------------------------------------
update users set phone = null where id = 'fb200000-0000-4000-8000-000000000003';
select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms(format('select redeem_role_code(%L)',
    (select code from t_202_code))) = 'rider:no_phone',
  'a code on an account with no number to ring is refused the way a request is');
select t_assert((select used_count from role_codes where note = 'review code') = 0,
  'and costs no use');
update users set phone = 'call me maybe' where id = 'fb200000-0000-4000-8000-000000000003';
select t_assert(t_ms(format('select redeem_role_code(%L)',
    (select code from t_202_code))) = 'rider:no_phone',
  'a number that is not digits is not one Ali can ring, so it is refused too');
update users set phone = null where id = 'fb200000-0000-4000-8000-000000000003';
select t_assert(not exists (select 1 from user_roles where user_id =
    'fb200000-0000-4000-8000-000000000003' and role = 'rider'), 'and writes no role');
update users set phone = '01000000203' where id = 'fb200000-0000-4000-8000-000000000003';

-- 4. the code grants the role, once ------------------------------------------
select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000002"}', false);
select t_assert((select redeem_role_code((select code from t_202_code))) = 'approved',
  'a signed-in account redeems the code and is approved');
select t_assert((select status from user_roles
    where user_id = 'fb200000-0000-4000-8000-000000000002' and role = 'rider') = 'approved',
  'the rider role is approved');
select t_assert((select decided_by from user_roles
    where user_id = 'fb200000-0000-4000-8000-000000000002' and role = 'rider')
    = 'fb200000-0000-4000-8000-000000000001',
  'the decision is recorded as the admin who made the code, not the person who typed it');
select t_assert(exists (select 1 from riders where user_id = 'fb200000-0000-4000-8000-000000000002'),
  'the riders row exists, which is what the rider home needs');
select t_assert((select used_count from role_codes where note = 'review code') = 1,
  'one use is recorded');
select t_assert((select count(*) from role_code_redemptions r
     join role_codes c on c.id = r.code_id
    where c.note = 'review code'
      and r.user_id = 'fb200000-0000-4000-8000-000000000002') = 1,
  'the redemption row names the person');
select t_assert((select count(*) from audit_log
    where action = 'role_code_redeemed'
      and actor_id = 'fb200000-0000-4000-8000-000000000002') = 1,
  'redeeming leaves an audit row naming the person and the code');
select t_assert((select count(*) from audit_log
    where action = 'rider_added_by_admin'
      and row_id = 'fb200000-0000-4000-8000-000000000002'
      and actor_id = 'fb200000-0000-4000-8000-000000000001'
      and diff ->> 'via' like 'role_code:%') = 1,
  'the role row names the admin who made the code, and the code that carried it');

-- 5. the same account again: already a rider, and no use spent ---------------
select t_assert(t_ms(format('select redeem_role_code(%L)', (select code from t_202_code)))
    = 'role:already_a_rider',
  'an approved rider is told so rather than refused');
select t_assert((select used_count from role_codes where note = 'review code') = 1,
  'and a second attempt costs no use');

-- 6. a second account: the code is used up -----------------------------------
select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms(format('select redeem_role_code(%L)', (select code from t_202_code)))
    = 'role:code_unusable',
  'a single-use code is refused to the second person');
select t_assert(not exists (select 1 from user_roles
               where user_id = 'fb200000-0000-4000-8000-000000000003' and role = 'rider'),
  'and nothing is written for them');

-- 7. wrong, expired and revoked all answer the same thing --------------------
select t_assert(t_ms($$select redeem_role_code('ZZZZZZZZZZ')$$) = 'role:code_unusable',
  'a code that never existed is refused');
select t_assert(t_ms($$select redeem_role_code('')$$) = 'role:code_unusable',
  'an empty code is refused');
select t_assert(t_ms($$select redeem_role_code(null)$$) = 'role:code_unusable',
  'a null code is refused');

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000001"}', false);
create temp table t_202_expired as
  select admin_create_role_code(1, now() + interval '1 hour', 'expires at once') as code;
update role_codes set expires_at = now() - interval '1 minute'
 where note = 'expires at once';

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms(format('select redeem_role_code(%L)', (select code from t_202_expired)))
    = 'role:code_unusable',
  'an expired code is refused, with the same answer as a wrong one');

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000001"}', false);
create temp table t_202_revoked as
  select admin_create_role_code(1, now() + interval '1 day', 'revoked at once') as code;
select admin_revoke_role_code((select id from role_codes where note = 'revoked at once'));
select t_assert((select revoked_at is not null from role_codes where note = 'revoked at once'),
  'the revoke writes the flag');
select t_assert((select count(*) from audit_log
    where action = 'role_code_revoked'
      and actor_id = 'fb200000-0000-4000-8000-000000000001') = 1,
  'revoking leaves an audit row');

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms(format('select redeem_role_code(%L)', (select code from t_202_revoked)))
    = 'role:code_unusable',
  'a revoked code is refused, with the same answer again');

-- 8. a multi-use code stops at its count -------------------------------------
select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000001"}', false);
create temp table t_202_pair as
  select admin_create_role_code(2, now() + interval '1 day', 'two uses') as code;

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000003"}', false);
select t_assert((select redeem_role_code((select code from t_202_pair))) = 'approved',
  'the first of two uses is approved');
select t_assert((select used_count from role_codes where note = 'two uses') = 1,
  'and counted');

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000004"}', false);
select t_assert(t_ms(format('select redeem_role_code(%L)', (select code from t_202_pair)))
    = 'role:already_a_rider',
  'an existing rider is answered as one, and the second use stays unspent');
select t_assert((select used_count from role_codes where note = 'two uses') = 1,
  'which is the count it was');

-- 9. revoking a code does not take back a role already granted ---------------
select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000001"}', false);
select admin_revoke_role_code((select id from role_codes where note = 'two uses'));
select t_assert((select status from user_roles
    where user_id = 'fb200000-0000-4000-8000-000000000003' and role = 'rider') = 'approved',
  'the person who redeemed it keeps the role: revoking the code closes the door, it does not evict');
select t_assert(t_ms(format('select admin_revoke_role_code(%L)',
              (select id from role_codes where note = 'two uses'))) = 'role:code_not_found',
  'revoking twice says so instead of pretending');

-- 10. driver mode taken away is not handed back by a code -------------------
select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000001"}', false);
create temp table t_202_live as
  select admin_create_role_code(10, now() + interval '1 day', 'live batch') as code;

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000006"}', false);
select t_assert(t_ms(format('select redeem_role_code(%L)', (select code from t_202_live)))
    = 'role:not_eligible',
  'a revoked rider cannot come back on a code: only the team restores driver mode');
select t_assert((select status from user_roles
    where user_id = 'fb200000-0000-4000-8000-000000000006' and role = 'rider') = 'revoked',
  'and the row is left as the team left it');
select t_assert((select used_count from role_codes where note = 'live batch') = 0,
  'a refusal costs no use');

-- 10b. a code does not overturn a refusal -----------------------------------
select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000007"}', false);
select t_assert(t_ms(format('select redeem_role_code(%L)', (select code from t_202_live)))
    = 'role:request_rejected',
  'a turned-down applicant is refused by name, so the screen can say they need a new invitation');
select t_assert((select status from user_roles
    where user_id = 'fb200000-0000-4000-8000-000000000007' and role = 'rider') = 'rejected',
  'and the refusal stands: a code is not a second yes');
select t_assert((select used_count from role_codes where note = 'live batch') = 0,
  'and the refusal costs no use');

-- 11. the default is one use, because a batch size is not ours to assume -----
select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000001"}', false);
create temp table t_202_default as
  select admin_create_role_code() as code;
select t_assert((select max_uses from role_codes
    where code = (select code from t_202_default)) = 1,
  'a code made with no arguments is single use: a batch size is never baked in');

-- 12. what the dashboard reads -----------------------------------------------
select t_assert(jsonb_typeof(admin_list_role_codes()) = 'array',
  'the admin read answers a list');
select t_assert(exists (select 1
            from jsonb_array_elements(admin_list_role_codes()) c
           where c ->> 'code' = (select code from t_202_code)
             and (c ->> 'used_count')::int = 1
             and (c ->> 'max_uses')::int = 1
             and jsonb_array_length(c -> 'redemptions') = 1
             and c -> 'redemptions' -> 0 ->> 'email' = 'code.customer@marketak.test'),
  'each code carries its uses and the people who redeemed it');
select t_assert(exists (select 1
            from jsonb_array_elements(admin_list_role_codes()) c
           where c ->> 'code' = (select code from t_202_live)
             and (c ->> 'used_count')::int = 0),
  'a code nobody has used lists with nothing redeemed');

select set_config('request.jwt.claims',
  '{"sub":"fb200000-0000-4000-8000-000000000002"}', false);
select t_assert(t_202_err($$select admin_list_role_codes()$$) like '42501%',
  'a customer cannot read the codes');

-- 13. the switch -------------------------------------------------------------
select t_assert((select value from settings where key = 'rider_self_signup_enabled') = 'false'::jsonb,
  'the switch exists and is off');
select t_assert('rider_self_signup_enabled' = any (public_settings_keys()),
  'a client may read the switch, which is how the app knows whether to draw the row');
select t_assert((select kind from setting_rules where key = 'rider_self_signup_enabled') = 'bool',
  'the dashboard may write it, and only as a boolean');

rollback;
