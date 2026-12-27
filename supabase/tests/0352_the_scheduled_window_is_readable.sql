-- 0352: the cart promises a scheduled order's free cancel from the dashboard
-- setting scheduled_free_cancel_before_min, and it promises nothing at all when
-- it cannot read it - CheckoutPolicy.promise returns null rather than a number
-- the server would not keep. Nothing asserted that the app's own read, a select
-- on settings as the role it runs as, actually returns that key. A settings
-- policy that stopped exposing it would leave every scheduled checkout silent
-- and no test would say so.
--
-- What this pins: the key is on the list the policy reads (public_settings_keys,
-- 0018 and its replacements), a guest and a customer can read it, it comes back
-- as a JSON number, and setting_rules still holds it as an int between 0 and
-- 1440 so the admin screen cannot save a value the app would refuse.
--
-- What it does not pin: the value. Ali changes this one from the dashboard, and
-- 0000_shipped_settings.sql's own note says pinning a hand-changeable number
-- only teaches everyone to edit the test.
--
-- Rolls back; it writes nothing.
reset role;
begin;

-- The API's own grants. On Supabase, default privileges give anon and
-- authenticated select on a new table in public, which is why the app reads
-- settings at all; this database is not Supabase and starts with neither, so
-- the test states them. What is under test is the row policy above them, not
-- the table grant - 027 and 042 grant the same way for the same reason.
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'grant select on settings to authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'grant select on settings to anon';
  end if;
end $g$;

insert into auth.users (id) values ('f9352000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, display_name)
  values ('f9352000-0000-4000-8000-000000000001', 'google', 'Customer');

-- the registry the settings policy reads, so a key that falls off it is caught
select t_assert(
  'scheduled_free_cancel_before_min' = any (public_settings_keys()),
  'the scheduled free-cancel window is on the public settings list');

-- the admin screen's rule for it: an int, 0 to 1440
select t_assert(
  exists (select 1 from setting_rules r
           where r.key = 'scheduled_free_cancel_before_min'
             and r.kind = 'int'
             and r.min_value = 0
             and r.max_value = 1440),
  'setting_rules keeps it an int between 0 and 1440');

-- the guest's read: the app asks before anyone signs in
select t_as_anon();
select t_assert(
  (select count(*) from settings where key = 'scheduled_free_cancel_before_min') = 1,
  'a guest reads the scheduled free-cancel window');
select t_assert(
  (select jsonb_typeof(value) from settings
    where key = 'scheduled_free_cancel_before_min') = 'number',
  'a guest gets it back as a number');

-- the customer's read: the cart asks as a signed-in user
reset role;
select t_as_authenticated('f9352000-0000-4000-8000-000000000001');
select t_assert(
  (select count(*) from settings where key = 'scheduled_free_cancel_before_min') = 1,
  'a customer reads the scheduled free-cancel window');
select t_assert(
  (select (value #>> '{}')::numeric from settings
    where key = 'scheduled_free_cancel_before_min') between 0 and 1440,
  'the value a customer reads is inside the range the admin screen allows');

reset role;
rollback;
