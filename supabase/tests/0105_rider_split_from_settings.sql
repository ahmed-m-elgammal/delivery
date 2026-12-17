-- Vendor deals must never change delivery earnings, including refusals.
-- Exercise the real checkout snapshot and both trigger-driven ledger paths.
begin;
update settings set value = '25' where key = 'commission_pct';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = null where key = 'delivery_range_km';
insert into auth.users (id) values
  ('10500000-0000-4000-8000-000000000001'),
  ('10500000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete) values
  ('10500000-0000-4000-8000-000000000001', 'google', true),
  ('10500000-0000-4000-8000-000000000002', 'google', true);
insert into addresses (id, user_id, line, phone, location) values
  ('10500000-0000-4000-8000-000000000003',
   '10500000-0000-4000-8000-000000000001', 'Test street', '01000000001',
   ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
insert into vendors (id, type_code, slug, name, status) values
  ('10500000-0000-4000-8000-000000000010', 'restaurant', 'split-test',
   '{"ar":"اختبار","en":"Test"}', 'active');
insert into vendor_branches (vendor_id, name, prep_time_min) values
  ('10500000-0000-4000-8000-000000000010', 'main', 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select id, d, '00:00', '00:00' from vendor_branches
    cross join generate_series(0, 6) d
   where vendor_id = '10500000-0000-4000-8000-000000000010';
insert into items (id, vendor_id, name, needs_preparation) values
  ('10500000-0000-4000-8000-000000000011',
   '10500000-0000-4000-8000-000000000010', '{"en":"Food"}', true);
insert into item_variants (id, item_id, label, price) values
  ('10500000-0000-4000-8000-000000000012',
   '10500000-0000-4000-8000-000000000011', '{}', 10000);
select set_config('request.jwt.claims',
  '{"sub":"10500000-0000-4000-8000-000000000001"}', true);

do $$
declare
  v_path text;
  v_deal numeric;
  v_order uuid;
  v_part uuid;
  v_expected bigint;
  v_rate numeric;
  v_before jsonb;
begin
  foreach v_path in array array['delivery', 'refusal'] loop
    -- Include zero and full overrides, not just the 15% discounted deal.
    foreach v_deal in array array[25, 15, 0, 100, null]::numeric[] loop
      update settings set value = '25' where key = 'commission_pct';
      update vendors set commission_pct_override = v_deal
       where id = '10500000-0000-4000-8000-000000000010';
      -- Clear test refusal debt before placing the next independent order.
      insert into ledger_entries (account_type, account_id, entry_type, amount)
        select 'customer', '10500000-0000-4000-8000-000000000001',
               'adjustment', -coalesce(sum(amount), 0) from ledger_entries
         where account_type = 'customer'
           and account_id = '10500000-0000-4000-8000-000000000001';
      perform set_config('request.jwt.claims',
        '{"sub":"10500000-0000-4000-8000-000000000001"}', true);
      v_order := place_order('10500000-0000-4000-8000-000000000003',
        '[{"variant_id":"10500000-0000-4000-8000-000000000012","quantity":1}]');
      perform set_config('request.jwt.claims', '', true);
      select id into v_part from order_parts where order_id = v_order;
      perform t_assert((select commission_pct = coalesce(v_deal, 25) from order_parts where id = v_part),
        'override remains stored for audit, not delivery pay');
      -- Changing today's setting cannot change an already priced order.
      update settings set value = '30' where key = 'commission_pct';
      update order_parts set rider_id = '10500000-0000-4000-8000-000000000002'
       where id = v_part;
      if v_path = 'delivery' then
        insert into order_events (order_id, part_id, status_code, actor_role)
          values (v_order, v_part, 'delivered', 'rider');
      else
        -- 0213 retires the refusals trigger: the writer is called directly
        update order_parts set status_code = 'on_the_way' where id = v_part; -- 0227: the door
        perform record_refusal_ledger(v_part);
      end if;
      perform t_assert((select amount = -1875 from ledger_entries
        where order_id = v_order and entry_type = 'rider_earning'),
        v_path || ': vendor override cannot change rider earning (25.00 -> 18.75)');
      perform t_assert((select amount = 625 from ledger_entries
        where order_id = v_order and entry_type = 'platform_fee'),
        v_path || ': platform keeps 6.25 regardless of vendor deal');
      perform t_assert((select amount = 10000 from ledger_entries
        where order_id = v_order and account_type = 'vendor'),
        v_path || ': vendor food is paid in full, no food commission');
      if v_path = 'delivery' then
        perform t_assert((select amount = 12500 from ledger_entries
          where order_id = v_order and entry_type = 'cash_collected'),
          'cash collected is unchanged by the split');
      end if;
      select jsonb_agg(to_jsonb(le) order by id) into v_before
        from ledger_entries le where order_id = v_order;
      perform record_delivery_ledger(v_order);
      if v_path = 'refusal' then update order_parts set status_code = 'on_the_way' where id = v_part; -- 0227: the door
        perform record_refusal_ledger(v_part); end if;
      perform t_assert((select jsonb_agg(to_jsonb(le) order by id) = v_before
        from ledger_entries le where order_id = v_order),
        v_path || ': retry leaves all ledger rows identical, fee once');
    end loop;

    -- A different GLOBAL setting does change earnings on newly priced orders.
    foreach v_rate in array array[20, 30]::numeric[] loop
      update settings set value = to_jsonb(v_rate) where key = 'commission_pct';
      -- Clear test refusal debt before placing the next independent order.
      insert into ledger_entries (account_type, account_id, entry_type, amount)
        select 'customer', '10500000-0000-4000-8000-000000000001',
               'adjustment', -coalesce(sum(amount), 0) from ledger_entries
         where account_type = 'customer'
           and account_id = '10500000-0000-4000-8000-000000000001';
      perform set_config('request.jwt.claims',
        '{"sub":"10500000-0000-4000-8000-000000000001"}', true);
      v_order := place_order('10500000-0000-4000-8000-000000000003',
        '[{"variant_id":"10500000-0000-4000-8000-000000000012","quantity":1}]');
      perform set_config('request.jwt.claims', '', true);
      select id into v_part from order_parts where order_id = v_order;
      update order_parts set rider_id = '10500000-0000-4000-8000-000000000002'
       where id = v_part;
      if v_path = 'delivery' then
        insert into order_events (order_id, part_id, status_code, actor_role)
          values (v_order, v_part, 'delivered', 'rider');
      else
        -- 0213 retires the refusals trigger: the writer is called directly
        update order_parts set status_code = 'on_the_way' where id = v_part; -- 0227: the door
        perform record_refusal_ledger(v_part);
      end if;
      v_expected := -(2500 - calc_commission(2500, v_rate));
      perform t_assert((select amount = v_expected from ledger_entries
        where order_id = v_order and entry_type = 'rider_earning'),
        v_path || ': global settings rate changes rider earning');
    end loop;

    -- Legacy orders without a snapshot use today's setting, never part rate.
    -- 2502 * 25% = 625.5, rounded half up to 626, earning 1876.
    update settings set value = '25' where key = 'commission_pct';
    insert into orders (customer_id, delivery_fee_total, settings_snapshot)
      values ('10500000-0000-4000-8000-000000000001', 2502, null)
      returning id into v_order;
    insert into order_parts (order_id, vendor_id, flow_code, commission_pct, rider_id)
      values (v_order, '10500000-0000-4000-8000-000000000010', 'delivery_platform',
        15, '10500000-0000-4000-8000-000000000002') returning id into v_part;
    if v_path = 'delivery' then
      insert into order_events (order_id, part_id, status_code, actor_role)
          values (v_order, v_part, 'delivered', 'rider');
    else
      update order_parts set status_code = 'on_the_way' where id = v_part; -- 0227: the door
        perform record_refusal_ledger(v_part);
    end if;
    perform t_assert((select amount = -1876 from ledger_entries
      where order_id = v_order and entry_type = 'rider_earning'),
      v_path || ': legacy fallback uses settings with integer half-up rounding');
  end loop;
end $$;
rollback;
