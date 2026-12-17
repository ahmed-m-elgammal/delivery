-- review item 9: shifts and rider_locations require the rider role;
-- review item 7: the hot-path indexes exist
insert into shifts (id, rider_id, started_at) values
  ('8fc00000-0000-4000-8000-000000000001', '63333333-3333-3333-3333-333333333333', now());
insert into rider_locations (rider_id, location) values
  ('63333333-3333-3333-3333-333333333333', ST_GeogFromText('SRID=4326;POINT(31.0 30.0)'));

-- the linked rider without the rider role cannot read his own shift yet
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"63333333-3333-3333-3333-333333333333"}', false);
select t_assert((select count(*) from shifts) = 0,
  'rider without the approved role sees no shifts');
select t_assert((select count(*) from rider_locations) = 0,
  'rider without the approved role sees no locations');
reset role;

-- with the approved rider role he sees his own rows only
insert into user_roles (user_id, role, status) values
  ('63333333-3333-3333-3333-333333333333', 'rider', 'approved');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"63333333-3333-3333-3333-333333333333"}', false);
select t_assert((select count(*) from shifts) = 1,
  'approved rider sees his own shift');
select t_assert((select count(*) from rider_locations) = 1,
  'approved rider sees his own location');
reset role;

-- the admin reads both for the live board (Q50)
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"64444444-4444-4444-4444-444444444444"}', false);
-- Scoped to the fixture rows on purpose. The admin sees every row in the
-- table, so an unscoped count also counts shifts this test did not create - on
-- the shared test project there are some, and the nightly went red on it from
-- 14 Dec while the same suite on a fresh container stayed green. What the
-- assert has to prove is that an admin reads a rider's row he does not own.
select t_assert((select count(*) from shifts
                 where id = '8fc00000-0000-4000-8000-000000000001') = 1,
  'admin reads shifts');
select t_assert((select count(*) from rider_locations
                 where rider_id = '63333333-3333-3333-3333-333333333333') = 1,
  'admin reads rider locations');
reset role;

-- a plain customer sees none of it
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"61111111-1111-1111-1111-111111111111"}', false);
select t_assert((select count(*) from shifts) = 0, 'customer sees no shifts');
select t_assert((select count(*) from rider_locations) = 0,
  'customer sees no rider locations');
reset role;

-- review item 7: every listed hot-path index exists
do $$
declare
  v_missing text;
begin
  select string_agg(idx, ', ') into v_missing
    from (values
      ('order_parts_order_idx'), ('order_items_part_idx'),
      ('order_events_part_idx'), ('ledger_entries_order_idx'),
      ('addresses_user_idx'), ('device_tokens_user_idx'),
      ('shifts_rider_idx'), ('vendor_staff_user_idx'),
      ('vendor_riders_rider_idx'), ('item_variants_item_idx'),
      ('weight_options_item_idx'), ('options_group_idx'),
      ('categories_vendor_idx'), ('vendor_branches_vendor_idx'),
      ('order_item_price_events_item_idx'), ('refusals_part_idx'),
      ('item_edits_vendor_idx'), ('branch_closures_branch_idx'),
      ('alerts_part_idx'), ('orders_promo_idx'),
      ('item_option_groups_group_idx'), ('option_variant_prices_variant_idx')
    ) as need(idx)
   where not exists (select 1 from pg_indexes
                     where schemaname = 'public' and indexname = need.idx);
  if v_missing is not null then
    raise exception 'TEST FAILED: missing indexes: %', v_missing;
  end if;
end $$;

-- 0025: the cached hold flag follows the order and new parts inherit it
insert into orders (id, customer_id, needs_confirmation_call) values
  ('8fc00000-0000-4000-8000-000000000010', '61111111-1111-1111-1111-111111111111', true);
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('8fc00000-0000-4000-8000-000000000011', '8fc00000-0000-4000-8000-000000000010',
   '6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'delivery_platform');
select t_assert((select is_held from order_parts
   where id = '8fc00000-0000-4000-8000-000000000011'),
  'a new part of a held order inherits the flag');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"62222222-2222-2222-2222-222222222222"}', false);
select t_assert((select count(*) from order_parts
   where id = '8fc00000-0000-4000-8000-000000000011') = 0,
  'vendor staff cannot see the held part');
reset role;
update orders set call_confirmed_at = now()
 where id = '8fc00000-0000-4000-8000-000000000010';
select t_assert((select not is_held from order_parts
   where id = '8fc00000-0000-4000-8000-000000000011'),
  'confirming the call clears the flag');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"62222222-2222-2222-2222-222222222222"}', false);
select t_assert((select count(*) from order_parts
   where id = '8fc00000-0000-4000-8000-000000000011') = 1,
  'vendor staff sees the part after the call is confirmed');
reset role;
