-- 0359 and 0360: her food is never collected, and a scheduled order keeps its
-- cancel window even after she accepts it.
--
-- Asked the way the customer meets it: the quote refuses pickup, the placement
-- refuses it too, and a 7pm order is still cancellable after the mom has tapped
-- Accept at 11am - which is what Q29 promises and what cancel_order used to take
-- away five minutes after placement.
--
-- Self-contained on the fb360 prefix, rolls back, creates no temp tables.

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
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';
update settings set value = '60' where key = 'scheduled_free_cancel_before_min';

-- the role this file's fixtures are written as, so a block that needs an
-- internal function can step back into it and return to the app's role
select set_config('t.owner0360', current_user, false);

insert into auth.users (id) values ('fb360000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('fb360000-0000-4000-8000-000000000001', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('fb360100-0000-4000-8000-000000000001', 'fb360000-0000-4000-8000-000000000001',
   'A street', '01036000001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb360200-0000-4000-8000-00000000000a', 'home_kitchen', 'fb360-mom', '{"ar": "أم أحمد"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fb360300-0000-4000-8000-00000000000a', 'fb360200-0000-4000-8000-00000000000a', 'home', 'Her street 4',
   array['01036000002'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 35);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb360300-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into items (id, vendor_id, name) values
  ('fb360400-0000-4000-8000-000000000001', 'fb360200-0000-4000-8000-00000000000a', '{"ar": "كشري"}');
insert into item_variants (id, item_id, label, price) values
  ('fb360500-0000-4000-8000-000000000001', 'fb360400-0000-4000-8000-000000000001', '{}', 5000);

select t_as_authenticated('fb360000-0000-4000-8000-000000000001');

-- ---- her food is delivered, never collected -----------------------------
select t_assert(t_ms($q$select quote_cart('fb360100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb360500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
  'pickup')$q$) = 'quote_cart:pickup_home_kitchen',
  'the quote refuses pickup from a home kitchen');
select t_assert(t_ms($q$select place_order('fb360100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb360500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
  null, 'pickup', null, null, null)$q$) = 'place_order:pickup_home_kitchen',
  'and placement refuses it too, so an older build cannot walk around it');
select t_assert(t_ms($q$select quote_cart('fb360100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb360500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
  'delivery')$q$) = 'ok',
  'delivery from her is quoted as it always was');

-- ---- a scheduled order keeps its window after she accepts ---------------
-- The slots the server offers are today's, so late at night there may be none.
-- That skip is said out loud rather than left as a green assertion that proved
-- nothing: the 0345 lesson.
do $sched$
declare
  v_slot timestamptz;
  v_order uuid;
  v_part uuid;
  v_window timestamptz;
  v_answer text;
begin
  -- The LAST slot of today, not the first. A slot inside the free-cancel window
  -- has its cancellable_until in the past the moment the order is placed, so
  -- the first slot offered at 19:20 (20:00) carries a window that closed at
  -- 19:00 and cancel_order refuses it for the window, not for acceptance. That
  -- is the rule working; the assertion needs a slot whose window is still open.
  select s.slot into v_slot
    from schedule_slots(array['fb360200-0000-4000-8000-00000000000a'::uuid]) s
   order by s.slot desc limit 1;

  if v_slot is null
     or v_slot - make_interval(mins => coalesce(setting_num('scheduled_free_cancel_before_min'), 60)::int) <= now() then
    raise notice '0360: no slot left today whose free-cancel window is still open, scheduled-cancel assertions SKIPPED';
    return;
  end if;

  v_order := place_order('fb360100-0000-4000-8000-000000000001',
    '[{"variant_id": "fb360500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
    null, 'delivery', null, null, v_slot);
  select id, cancellable_until into v_part, v_window
    from order_parts where order_id = v_order;
  perform t_assert(v_window = v_slot - interval '60 minutes',
    'the free cancel runs to the hour before the slot, not five minutes from the tap');

  -- the mom taps Accept the moment the order lands on her board: the tap she is
  -- invited to make at 11am for a 7pm order. order_part_advance is internal, so
  -- step into the owner for it and back into the app's role.
  perform set_config('role', current_setting('t.owner0360'), false);
  perform order_part_advance(v_part, 'accept', null, gen_random_uuid(), 'vendor_staff', null);
  perform set_config('role', 'authenticated', false);

  perform t_assert((select count(*) from order_events
                     where part_id = v_part and status_code = 'accepted') = 1,
    'the shop has accepted it');

  v_answer := t_ms(format('select cancel_order(%L::uuid)', v_order));
  perform t_assert(v_answer = 'ok',
    'and the customer can still cancel, because for a scheduled order the window is the clock (answer: '
    || v_answer || ')');
  perform t_assert((select cancelled_at is not null from orders where id = v_order),
    'the order is actually cancelled');
end $sched$;

-- ---- an order for now keeps the rule it always had -----------------------
do $now$
declare
  v_order uuid;
  v_part uuid;
  v_answer text;
begin
  v_order := place_order('fb360100-0000-4000-8000-000000000001',
    '[{"variant_id": "fb360500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
    null, 'delivery', null, null, null);
  select id into v_part from order_parts where order_id = v_order;
  perform set_config('role', current_setting('t.owner0360'), false);
  perform order_part_advance(v_part, 'accept', null, gen_random_uuid(), 'vendor_staff', null);
  perform set_config('role', 'authenticated', false);
  v_answer := t_ms(format('select cancel_order(%L::uuid)', v_order));
  perform t_assert(v_answer = 'cancel_order:vendor_accepted',
    'an order for now is still locked once the shop accepts it (answer: ' || v_answer || ')');
end $now$;

rollback;
