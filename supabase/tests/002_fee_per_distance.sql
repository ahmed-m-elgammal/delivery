-- fee engine, per-distance mode (rules-v1 Q2, Q44, Q45)
update settings set value = '"per_distance"' where key = 'delivery_fee_mode';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '500' where key = 'per_km_rate';
update settings set value = '1.3' where key = 'distance_factor';
update settings set value = '1' where key = 'vendor_gap_km';

-- first vendor: base + rate x (2.0 km x 1.3) = 2500 + 500 x 2.6 = 3800
select t_assert(
  (calc_delivery_fee('[{"distance_km": 2.0}]') ->> 'fee_piasters')::bigint = 3800,
  'per-distance first vendor = base + rate x km x factor');

-- minimum fee is the flat base: at zero distance the fee is exactly the base
select t_assert(
  (calc_delivery_fee('[{"distance_km": 0}]') ->> 'fee_piasters')::bigint = 2500,
  'per-distance minimum is the base');

-- second vendor within the 1 km gap: only the 25% step, 3800 + 625 = 4425
select t_assert(
  (calc_delivery_fee('[{"distance_km": 2.0},{"distance_km": 1.0,"gap_km": 0.5}]')
     ->> 'fee_piasters')::bigint = 4425,
  'nearby second vendor adds only the 25% step');

-- second vendor 3 km away (x1.3 = 3.9): step + rate x 3.9 = 625 + 1950
-- (whole gap charged per km, SPEC PICK delegated by Ali)
-- total 3800 + 625 + 1950 = 6375
select t_assert(
  (calc_delivery_fee('[{"distance_km": 2.0},{"distance_km": 4.0,"gap_km": 3.0}]')
     ->> 'fee_piasters')::bigint = 6375,
  'far second vendor adds the step plus per-km on the whole gap');

-- out of range per_distance: range 5 km, leg 8 km x1.3 = 10.4 -> extra 5.4 x 500
-- = 2700, added once, not multiplied by steps
update settings set value = '5' where key = 'delivery_range_km';
select t_assert(
  (calc_delivery_fee('[{"distance_km": 8.0}]') ->> 'fee_piasters')::bigint =
    (calc_delivery_fee('[{"distance_km": 8.0}]') ->> 'unrounded')::numeric::bigint,
  'per-distance out-of-range fee computes');
select t_assert(
  (calc_delivery_fee('[{"distance_km": 8.0}]') ->> 'fee_piasters')::bigint = 2500 + 500 * 10.4 + 500 * 5.4,
  'out-of-range extra is per-km beyond the range, added once');
select t_assert(
  ((calc_delivery_fee('[{"distance_km": 8.0}]') ->> 'out_of_range')::boolean),
  'out_of_range flag set');

-- two out-of-range legs add two extras (Q6)
select t_assert(
  (calc_delivery_fee('[{"distance_km": 8.0},{"distance_km": 8.0,"gap_km": 0.2}]')
     ->> 'out_of_range_legs')::int = 2,
  'two out-of-range legs counted');

-- doubling stays an option: doubles the fee once
update settings set value = '"double"' where key = 'out_of_range_rule';
select t_assert(
  (calc_delivery_fee('[{"distance_km": 8.0}]') ->> 'fee_piasters')::bigint =
    2 * (2500 + 500 * 10.4),
  'double rule doubles the fee once');

-- no range set (Q3 deferred): nothing counts as out of range
update settings set value = 'null' where key = 'delivery_range_km';
update settings set value = '"per_distance"' where key = 'out_of_range_rule';
select t_assert(
  not ((calc_delivery_fee('[{"distance_km": 80.0}]') ->> 'out_of_range')::boolean),
  'no range set means nothing is out of range');
update settings set value = '"flat"' where key = 'delivery_fee_mode';
