-- 0346: her slot and her day have a number, and the third order is refused.
--
-- Asked as the customer meets it: two orders fit in a slot, the third does not,
-- and a day with three orders in it refuses the next one whatever slot it asks
-- for. A vendor with no numbers is uncapped, which is every vendor today.
--
-- Self-contained on the fb346 prefix, rolls back, creates no temp tables.

reset role;
begin;
do $wrap$
begin
  execute $fn$
    create or replace function auth.uid() returns uuid language sql stable as $body$
      select coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
    $body$
  $fn$;
exception when insufficient_privilege then
  raise notice 'auth.uid replacement skipped (read-only auth schema)';
end $wrap$;
grant usage on schema public to authenticated;
do $wrap$
begin
  execute 'grant usage on schema auth to authenticated';
  execute 'grant execute on function auth.uid() to authenticated';
exception when insufficient_privilege then
  raise notice 'auth schema grants skipped (managed Supabase)';
end $wrap$;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

create or replace function t_msg_0346(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlerrm;
end $f$;
grant execute on function t_msg_0346(text) to authenticated;

insert into auth.users (id) values
  ('fb346000-0000-4000-8000-000000000001'),
  ('fb346000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete) values
  ('fb346000-0000-4000-8000-000000000001', 'google', true),
  ('fb346000-0000-4000-8000-000000000002', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('fb346100-0000-4000-8000-000000000001', 'fb346000-0000-4000-8000-000000000001',
   'A street', '01034600001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)')),
  ('fb346100-0000-4000-8000-000000000002', 'fb346000-0000-4000-8000-000000000002',
   'B street', '01034600002', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode, slot_capacity, day_capacity) values
  ('fb346200-0000-4000-8000-00000000000a', 'home_kitchen', 'fb346-mom', '{"ar": "أم أحمد"}', 'active', 'platform_riders', 2, 3),
  ('fb346200-0000-4000-8000-00000000000b', 'home_kitchen', 'fb346-mom2', '{"ar": "أم محمد"}', 'active', 'platform_riders', null, null);
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fb346300-0000-4000-8000-00000000000a', 'fb346200-0000-4000-8000-00000000000a', 'home', 'Her street 4', array['01034600003'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 35),
  ('fb346300-0000-4000-8000-00000000000b', 'fb346200-0000-4000-8000-00000000000b', 'home', 'Her street 5', array['01034600004'], ST_GeogFromText('SRID=4326;POINT(31.23 30.00)'), 35);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b, w, '00:00', '00:00' from unnest(array[
    'fb346300-0000-4000-8000-00000000000a'::uuid,
    'fb346300-0000-4000-8000-00000000000b'::uuid]) b, generate_series(0, 6) w;
insert into items (id, vendor_id, name) values
  ('fb346400-0000-4000-8000-000000000001', 'fb346200-0000-4000-8000-00000000000a', '{"ar": "كشري"}'),
  ('fb346400-0000-4000-8000-000000000002', 'fb346200-0000-4000-8000-00000000000b', '{"ar": "ملوخية"}');
insert into item_variants (id, item_id, label, price) values
  ('fb346500-0000-4000-8000-000000000001', 'fb346400-0000-4000-8000-000000000001', '{}', 5000),
  ('fb346500-0000-4000-8000-000000000002', 'fb346400-0000-4000-8000-000000000002', '{}', 5000);

create temp table s346 (name text primary key, at timestamptz);
grant all on s346 to authenticated;
-- Two half hours from the server's own list, never now() + N hours: a slot
-- three hours out is tomorrow in Cairo after 21:00 and the same-day rule
-- refuses it, so this file went red every night for a reason that was not a
-- defect. When fewer than two legal slots are left today the capacity
-- assertions below have nothing to place, and they say so out loud.
-- schedule_slots answers for a signed-in caller, so the claims are set for the
-- read. The role stays the owner here on purpose: the runner resets the app
-- role's privileges between files, and this file only needs auth.uid() to
-- answer, which the claims alone do.
select set_config('request.jwt.claims',
                  json_build_object('sub', 'fb346000-0000-4000-8000-000000000001',
                                    'role', 'authenticated')::text, false);
select set_config('request.jwt.claim.sub', 'fb346000-0000-4000-8000-000000000001', false);
insert into s346
select case when rn = 1 then 'slot_a' else 'slot_b' end, slot
  from (select s.slot, row_number() over (order by s.slot) as rn
          from schedule_slots(array['fb346200-0000-4000-8000-00000000000a'::uuid]) s) q
 where rn <= 2;

-- one call per placement, so each answer can be read
create or replace function t_place_0346(p_user uuid, p_address uuid, p_variant uuid, p_slot timestamptz)
returns text
language plpgsql as $f$
begin
  perform set_config('request.jwt.claims',
                     json_build_object('sub', p_user::text, 'role', 'authenticated')::text, false);
  perform set_config('request.jwt.claim.sub', p_user::text, false);
  perform set_config('role', 'authenticated', false);
  begin
    perform place_order(p_address,
      jsonb_build_array(jsonb_build_object('variant_id', p_variant, 'quantity', 1)),
      null, 'delivery', null, null, p_slot);
    return 'ok';
  exception when others then
    return sqlerrm;
  end;
end $f$;
grant execute on function t_place_0346(uuid, uuid, uuid, timestamptz) to authenticated;

do $cap$
begin
  if (select count(*) from s346) < 2 then
    raise notice '0346: fewer than two legal slots are left today, capacity assertions SKIPPED';
    return;
  end if;

  -- ---- two fit in the slot, the third does not ----------------------------
  perform t_assert(t_place_0346('fb346000-0000-4000-8000-000000000001',
    'fb346100-0000-4000-8000-000000000001', 'fb346500-0000-4000-8000-000000000001',
    (select at from s346 where name = 'slot_a')) = 'ok',
    'her first order in a slot is taken');
  perform t_assert(t_place_0346('fb346000-0000-4000-8000-000000000002',
    'fb346100-0000-4000-8000-000000000002', 'fb346500-0000-4000-8000-000000000001',
    (select at from s346 where name = 'slot_a')) = 'ok',
    'her second order in the same slot is taken');
  perform t_assert(t_place_0346('fb346000-0000-4000-8000-000000000001',
    'fb346100-0000-4000-8000-000000000001', 'fb346500-0000-4000-8000-000000000001',
    (select at from s346 where name = 'slot_a')) = 'place_order:slot_full',
    'the third order in that slot is refused, because her slot takes two');

  -- ---- and the day runs out before the slot does --------------------------
  perform t_assert(t_place_0346('fb346000-0000-4000-8000-000000000001',
    'fb346100-0000-4000-8000-000000000001', 'fb346500-0000-4000-8000-000000000001',
    (select at from s346 where name = 'slot_b')) = 'ok',
    'a third order in the day, in another slot, is taken');
  perform t_assert(t_place_0346('fb346000-0000-4000-8000-000000000002',
    'fb346100-0000-4000-8000-000000000002', 'fb346500-0000-4000-8000-000000000001',
    (select at from s346 where name = 'slot_b')) = 'place_order:day_full',
    'the fourth is refused, because her day takes three');

  -- ---- no numbers, no cap -------------------------------------------------
  perform t_assert(t_place_0346('fb346000-0000-4000-8000-000000000001',
    'fb346100-0000-4000-8000-000000000001', 'fb346500-0000-4000-8000-000000000002',
    (select at from s346 where name = 'slot_a')) = 'ok',
    'a mom with no numbers takes another order in a slot that is full for the other');

end $cap$;

rollback;
