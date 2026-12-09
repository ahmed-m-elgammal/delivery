-- The settings the business model runs on, asserted as the migrations ship
-- them. Every other test that needs one of these sets it itself, so a
-- migration that changes one by accident has nothing to fail against: the
-- cart flag went to false on 9 Dec that way and no SQL test noticed.
--
-- This file reads the table as seeded and names the value it expects. A
-- deliberate change belongs here, in the same commit.
--
-- It carries its own assertion instead of t_assert on purpose: the shell glob
-- in tools/run_db_tests.sh runs it before 000_assert_helper.sql, so a helper
-- call here would fail on a fresh database for the wrong reason. It sorts
-- first because the suite runs in one session and later files leave the
-- settings changed.
--
-- max_vendors_per_cart is deliberately not here. It is a number Ali changes by
-- hand from the admin dashboard whenever he wants, so pinning it would fail on
-- a legitimate change and teach everyone to edit this test. The flag above it
-- is different: it decides whether the feature exists at all, and it is the
-- one that went to false on 9 Dec unnoticed.
--
-- Rolls back; it writes nothing.
begin;

do $shipped$
declare
  r record;
  v_value jsonb;
  v_fee bigint;
begin
  for r in
    select * from (values
      ('multi_vendor_cart_enabled',       'true'::jsonb,  'a cart may hold more than one vendor'),
      ('extra_vendor_fee_pct',            '25'::jsonb,    'the extra-vendor step, per extra vendor'),
      ('fee_formula',                     '"additive"'::jsonb, 'the step is added, not compounded'),
      ('delivery_fee_mode',               '"flat"'::jsonb, 'one global fee mode'),
      ('delivery_fee_rounding',           '"down"'::jsonb, 'rounding applied once, at the end'),
      ('base_delivery_fee',               '2500'::jsonb,  'the flat fee, 25.00 EGP'),
      ('per_km_rate',                     '500'::jsonb,   'per-km rate, 5.00 EGP'),
      ('vendor_gap_km',                   '1'::jsonb,     'the vendor-to-vendor gap'),
      ('commission_pct',                  '25'::jsonb,    'commission on a platform part'),
      ('cancel_window_min',               '5'::jsonb,     'the customer cancel window'),
      ('refusal_flag_count',              '2'::jsonb,     'refusals that flag a customer'),
      ('refusal_window_days',             '90'::jsonb,    'the window those refusals count in'),
      ('unavailable_item_cancel_min',     '3'::jsonb,     'the unavailable-item cancel time'),
      ('vendor_alert_min',                '2'::jsonb,     'the vendor alert timer')
    ) as t(key, shipped, meaning)
  loop
    select value into v_value from settings where key = r.key;
    if v_value is null then
      raise exception 'TEST FAILED: setting % is not seeded (%)', r.key, r.meaning;
    end if;
    if v_value <> r.shipped then
      raise exception 'TEST FAILED: setting % ships as % (%), found %',
        r.key, r.shipped, r.meaning, v_value;
    end if;
  end loop;

  -- The fee engine reads these by name. A migration that renames a key without
  -- moving the reader leaves a null fee, and a null fee is a free order.
  v_fee := (calc_delivery_fee('[{"distance_km": 2.0}]') ->> 'fee_piasters')::bigint;
  if v_fee is distinct from 2500 then
    raise exception 'TEST FAILED: the seeded fee mode and base fee price a single-vendor cart at 2500, found %',
      coalesce(v_fee::text, 'no fee');
  end if;
end $shipped$;

rollback;
