-- 0049: only an admin writes settings, every value is checked against
-- setting_rules, a card saves whole or not at all, and history records real
-- changes with the admin's id. Runs as the authenticated role. Rolls back.
-- the single-session runner can hand this file the role the previous test
-- left set; the fixtures below need the owner.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
insert into auth.users (id) values
  ('f9111111-1111-4111-8111-111111111111'),
  ('f9222222-2222-4222-8222-222222222222');
insert into users (id, auth_provider, display_name) values
  ('f9111111-1111-4111-8111-111111111111', 'google', 'Ali'),
  ('f9222222-2222-4222-8222-222222222222', 'google', 'Customer');
insert into user_roles (user_id, role, status) values
  ('f9111111-1111-4111-8111-111111111111', 'admin', 'approved');

create or replace function t_fails_042(p_sql text, p_state text, p_msg text default null) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state and (p_msg is null or sqlerrm = p_msg);
end $f$;
grant execute on function t_fails_042(text, text, text) to authenticated;

-- every seeded setting has a rule, so the screen can edit all of them.
-- Allow-list, keys other migrations seed on the shared marketak-test database
-- and this tree cannot give a rule: service_area_* labels (0054) are set by
-- migration or SQL and are not screen values; branch_prep_time_min and
-- branch_prep_time_max (0051) and push_function_url (0047) get their rules from
-- a later migration (0061), not from here. wallet_sms_function_url (0243) is a
-- deployment address like push_function_url: set by the deploy workflow, never
-- by an admin, so it has no rule on purpose. wallet_payment_ussd_template (0241)
-- has no rule because setting_rules has no text kind (0061's note): the string
-- is built from wallet_payment_number, which does carry a phone rule.
select t_assert(not exists (select 1 from settings s
  where s.key not like 'service\_area\_%'
    and s.key not in ('branch_prep_time_min', 'branch_prep_time_max', 'push_function_url',
                      'wallet_sms_function_url', 'wallet_payment_ussd_template')
    and not exists (select 1 from setting_rules r where r.key = s.key)),
  'every seeded setting has a rule');

-- a customer cannot write or read history
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f9222222-2222-4222-8222-222222222222"}', false);
select t_assert(t_fails_042($q$select update_settings('{"commission_pct": 30}')$q$, '42501'),
  'a customer cannot change settings');
select t_assert(t_fails_042($q$select * from list_settings_history()$q$, '42501'),
  'a customer cannot read history');
reset role;
select t_assert(setting_num('commission_pct') = 25, 'the customer attempt changed nothing');

-- no session at all
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_fails_042($q$select update_settings('{"commission_pct": 30}')$q$, '42501'),
  'no session cannot change settings');

-- the admin saves a card: two keys, one call
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f9111111-1111-4111-8111-111111111111"}', false);
select t_assert(update_settings('{"commission_pct": 22.5, "base_delivery_fee": 3000}') = 2, 'two keys changed');
select t_assert(setting_num('commission_pct') = 22.5 and setting_num('base_delivery_fee') = 3000, 'values saved');
select t_assert((select updated_by from settings where key = 'base_delivery_fee') = 'f9111111-1111-4111-8111-111111111111',
  'updated_by is the admin');
-- the same values again change nothing and add no history
select t_assert(update_settings('{"commission_pct": 22.5, "base_delivery_fee": 3000}') = 0, 'same values: nothing changed');
reset role;
select t_assert((select count(*) from settings_history where key = 'commission_pct' and new_value = '22.5') = 1,
  'one history row for the change, none for the repeat');
select t_assert((select old_value from settings_history where key = 'commission_pct' order by id desc limit 1) = '25',
  'history keeps the old value');
select t_assert((select changed_by from settings_history where key = 'base_delivery_fee' order by id desc limit 1)
  = 'f9111111-1111-4111-8111-111111111111', 'history records the admin');

-- bad values are refused with a code and the key, and a bad pair blocks the good one
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f9111111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_042($q$select update_settings('{"commission_pct": 31, "per_km_rate": -1}')$q$, 'P0001',
  'update_settings:invalid_value:per_km_rate'), 'negative money refused, names the key');
reset role;
select t_assert(setting_num('commission_pct') = 22.5, 'the good key did not save beside a bad one');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f9111111-1111-4111-8111-111111111111"}', false);
select t_assert(t_fails_042($q$select update_settings('{"base_delivery_fee": 2500.5}')$q$, 'P0001',
  'update_settings:invalid_value:base_delivery_fee'), 'a fraction of a piaster is refused');
select t_assert(t_fails_042($q$select update_settings('{"max_vendors_per_cart": 4}')$q$, 'P0001',
  'update_settings:invalid_value:max_vendors_per_cart'), 'vendor cap is 3 or 5');
select t_assert(update_settings('{"max_vendors_per_cart": 5}') = 1, 'vendor cap 5 is allowed');
select t_assert(t_fails_042($q$select update_settings('{"fee_formula": "Additive"}')$q$, 'P0001',
  'update_settings:invalid_value:fee_formula'), 'choices are exact');
select t_assert(t_fails_042($q$select update_settings('{"multi_vendor_cart_enabled": "true"}')$q$, 'P0001',
  'update_settings:invalid_value:multi_vendor_cart_enabled'), 'a flag is a boolean, not a string');
select t_assert(t_fails_042($q$select update_settings('{"cancel_window_min": null}')$q$, 'P0001',
  'update_settings:invalid_value:cancel_window_min'), 'a required setting cannot be cleared');
select t_assert(t_fails_042($q$select update_settings('{"made_up_key": 1}')$q$, 'P0001',
  'update_settings:unknown_setting:made_up_key'), 'unknown key refused');
select t_assert(t_fails_042($q$select update_settings('{}')$q$, 'P0001', 'update_settings:nothing_to_save:'),
  'an empty save is refused');
select t_assert(t_fails_042($q$select update_settings('{"help_whatsapp_number": "call me"}')$q$, 'P0001',
  'update_settings:invalid_value:help_whatsapp_number'), 'phone must be digits');

-- optional settings can be set and cleared again
select t_assert(update_settings('{"delivery_range_km": 12.5, "help_whatsapp_number": "+201000000000"}') = 2,
  'optional settings set');
select t_assert(setting_num('delivery_range_km') = 12.5, 'range saved');
select t_assert(update_settings('{"delivery_range_km": null}') = 1, 'optional setting cleared');
select t_assert((select value from settings where key = 'delivery_range_km') is null, 'cleared to null');

-- the admin reads history, newest first, with their name
select t_assert((select count(*) from list_settings_history(5)) = 5, 'limit is honored');
select t_assert((select changed_by_name from list_settings_history(1)) = 'Ali', 'history carries the changer name');
select t_assert((select key from list_settings_history(1)) = 'delivery_range_km', 'newest first');
reset role;

-- history stays append-only
select t_assert(t_fails_042($q$update settings_history set key = 'x'$q$, 'P0001'), 'history cannot be edited');
rollback;
