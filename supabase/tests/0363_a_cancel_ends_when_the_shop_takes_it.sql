-- 0363: a cancel ends when a shop takes the order, and nothing else closes it.
--
-- Four blocks, each one a way the old window could refuse a customer who was
-- entitled to cancel, or a way the new rule could go too far:
--   1. cancel_window_min is 0 and the order still cancels - there is no clock.
--   2. a slot 40 minutes out cancels - the case that started this, where the
--      window had closed 20 minutes before the order was placed.
--   3. a shop that has accepted closes it, for an order for now and for a
--      scheduled one alike - the reversal of 0360 for scheduled orders.
--   4. a part the SYSTEM accepted does not close it (0119) - the one way this
--      rule could quietly make every auto-accepted order uncancellable the
--      instant it is placed.
--
-- Self-contained on the fb363 prefix, rolls back, creates no temp tables.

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
update settings set value = '30' where key = 'scheduled_min_lead_min';
update settings set value = '60' where key = 'scheduled_free_cancel_before_min';

-- the role this file's fixtures are written as, so a block that needs an
-- internal function can step back into it and return to the app's role
select set_config('t.owner0363', current_user, false);

insert into auth.users (id) values ('fb363000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete) values
  ('fb363000-0000-4000-8000-000000000001', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('fb363100-0000-4000-8000-000000000001', 'fb363000-0000-4000-8000-000000000001',
   'A street', '01036300001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb363200-0000-4000-8000-00000000000a', 'restaurant', 'fb363-shop', '{"ar": "مطعم"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fb363300-0000-4000-8000-00000000000a', 'fb363200-0000-4000-8000-00000000000a', 'main', 'Shop street 4',
   array['01036300002'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 35);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb363300-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into items (id, vendor_id, name) values
  ('fb363400-0000-4000-8000-000000000001', 'fb363200-0000-4000-8000-00000000000a', '{"ar": "كشري"}');
insert into item_variants (id, item_id, label, price) values
  ('fb363500-0000-4000-8000-000000000001', 'fb363400-0000-4000-8000-000000000001', '{}', 5000);
-- nothing to prepare, so place_order accepts this one itself (0119)
insert into items (id, vendor_id, name, needs_preparation) values
  ('fb363400-0000-4000-8000-000000000002', 'fb363200-0000-4000-8000-00000000000a', '{"ar": "عصير"}', false);
insert into item_variants (id, item_id, label, price) values
  ('fb363500-0000-4000-8000-000000000002', 'fb363400-0000-4000-8000-000000000002', '{}', 1500);

select t_as_authenticated('fb363000-0000-4000-8000-000000000001');

-- ---- 1. there is no clock -------------------------------------------------
-- cancel_window_min 0 made cancellable_until now() at placement, so the old
-- window check refused the cancel outright. The rule is the shop's answer, so
-- this order cancels.
update settings set value = '0' where key = 'cancel_window_min';
do $clock$
declare
  v_order uuid;
  v_answer text;
begin
  v_order := place_order('fb363100-0000-4000-8000-000000000001',
    '[{"variant_id": "fb363500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
    null, 'delivery', null, null, null);
  v_answer := t_ms(format('select cancel_order(%L::uuid)', v_order));
  perform t_assert(v_answer = 'ok',
    'an order for now cancels although its window is zero (answer: ' || v_answer || ')');
  perform t_assert((select cancelled_at is not null from orders where id = v_order),
    'and it is actually cancelled');
end $clock$;
update settings set value = '5' where key = 'cancel_window_min';

-- ---- 2. a slot inside the first hour is cancellable ----------------------
do $near$
declare
  v_slot timestamptz := now() + interval '40 minutes';
  v_order uuid;
  v_answer text;
begin
  if (v_slot at time zone 'Africa/Cairo')::date
     <> (now() at time zone 'Africa/Cairo')::date then
    raise notice '0363: 40 minutes from now is another Cairo day, the near-slot block is SKIPPED';
    return;
  end if;

  v_order := place_order('fb363100-0000-4000-8000-000000000001',
    '[{"variant_id": "fb363500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
    null, 'delivery', null, null, v_slot);
  v_answer := t_ms(format('select cancel_order(%L::uuid)', v_order));
  perform t_assert(v_answer = 'ok',
    'a slot 40 minutes out cancels; its old deadline closed 20 minutes before it was placed (answer: '
    || v_answer || ')');
end $near$;

-- ---- 3. a shop that answers closes it ------------------------------------
do $accepted$
declare
  v_order uuid;
  v_part uuid;
  v_answer text;
  v_slot timestamptz := now() + interval '40 minutes';
  v_sched uuid;
begin
  v_order := place_order('fb363100-0000-4000-8000-000000000001',
    '[{"variant_id": "fb363500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
    null, 'delivery', null, null, null);
  select id into v_part from order_parts where order_id = v_order;
  -- the shop taps Accept on its board
  perform set_config('role', current_setting('t.owner0363'), false);
  perform order_part_advance(v_part, 'accept', null, gen_random_uuid(), 'vendor_staff', null);
  perform set_config('role', 'authenticated', false);

  v_answer := t_ms(format('select cancel_order(%L::uuid)', v_order));
  perform t_assert(v_answer = 'cancel_order:vendor_accepted',
    'an order the shop has taken cannot be cancelled (answer: ' || v_answer || ')');

  -- and a scheduled one now behaves the same way: 0360 used to let it run past
  -- the shop's own tap, because for a scheduled order the window was the clock
  if (v_slot at time zone 'Africa/Cairo')::date
     = (now() at time zone 'Africa/Cairo')::date then
    v_sched := place_order('fb363100-0000-4000-8000-000000000001',
      '[{"variant_id": "fb363500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb,
      null, 'delivery', null, null, v_slot);
    select id into v_part from order_parts where order_id = v_sched;
    perform set_config('role', current_setting('t.owner0363'), false);
    perform order_part_advance(v_part, 'accept', null, gen_random_uuid(), 'vendor_staff', null);
    perform set_config('role', 'authenticated', false);
    v_answer := t_ms(format('select cancel_order(%L::uuid)', v_sched));
    perform t_assert(v_answer = 'cancel_order:vendor_accepted',
      'a scheduled order closes on the shop''s own tap too (answer: ' || v_answer || ')');
  else
    raise notice '0363: no same-day slot for the scheduled half of block 3, SKIPPED';
  end if;
end $accepted$;

-- ---- 4. the SYSTEM accepting is not the shop taking it --------------------
-- An order of items with nothing to prepare is accepted by place_order itself
-- (0119), with role system, in the same commit. Reading accepted_at alone would
-- make that order uncancellable the instant it exists, which is the trap this
-- block exists for.
do $system$
declare
  v_order uuid;
  v_part uuid;
  v_answer text;
begin
  v_order := place_order('fb363100-0000-4000-8000-000000000001',
    '[{"variant_id": "fb363500-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb,
    null, 'delivery', null, null, null);
  select id into v_part from order_parts where order_id = v_order;
  perform t_assert((select accepted_at is not null and status_code = 'accepted'
                      from order_parts where id = v_part),
    'the server accepted it at placement, so accepted_at is set and it sits at accepted');
  perform t_assert(exists (select 1 from order_events
                            where part_id = v_part and status_code = 'accepted'
                              and actor_role = 'system'),
    'and the accept event is the system''s, not a person''s');
  v_answer := t_ms(format('select cancel_order(%L::uuid)', v_order));
  perform t_assert(v_answer = 'ok',
    'so the order is still cancellable (answer: ' || v_answer || ')');
end $system$;

rollback;
