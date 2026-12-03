-- fee engine, flat mode (rules-v1 section 1; spec worked examples)
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = '"down"' where key = 'delivery_fee_rounding';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '2500' where key = 'base_delivery_fee';

-- Ali's example: single vendor, flat base 2500 (25.00)
select t_assert(
  (calc_delivery_fee('[{"distance_km": 2.0}]') ->> 'fee_piasters')::bigint = 2500,
  'flat single vendor is the base fee');

-- 3 vendors additive: 2500 + 2 x 625 = 3750 (37.50), the "last figure"
select t_assert(
  (calc_delivery_fee('[{"distance_km": 1},{"distance_km": 1,"gap_km": 0.5},{"distance_km": 1,"gap_km": 0.5}]')
     ->> 'fee_piasters')::bigint = 3750,
  'flat 3 vendors additive = 3750');

-- compounding: 2500 x 1.25^2 = 3906.25, delivery fee rounds down -> 3906 (39.06)
update settings set value = '"compounding"' where key = 'fee_formula';
select t_assert(
  (calc_delivery_fee('[{"distance_km": 1},{"distance_km": 1,"gap_km": 0.5},{"distance_km": 1,"gap_km": 0.5}]')
     ->> 'fee_piasters')::bigint = 3906,
  'flat 3 vendors compounding = 3906 (down)');

-- rounding up as a dashboard option -> 3907
update settings set value = '"up"' where key = 'delivery_fee_rounding';
select t_assert(
  (calc_delivery_fee('[{"distance_km": 1},{"distance_km": 1,"gap_km": 0.5},{"distance_km": 1,"gap_km": 0.5}]')
     ->> 'fee_piasters')::bigint = 3907,
  'flat 3 vendors compounding = 3907 (up)');
update settings set value = '"down"' where key = 'delivery_fee_rounding';
update settings set value = '"additive"' where key = 'fee_formula';
