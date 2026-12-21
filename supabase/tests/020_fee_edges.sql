-- Extra edge and negative tests: fee, commission, rounding (rules-v1 sections 1 and 3).
-- Runs in a transaction that rolls back so settings changes never leak.
begin;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '500' where key = 'per_km_rate';
update settings set value = '1.3' where key = 'distance_factor';
update settings set value = '1' where key = 'vendor_gap_km';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"down"' where key = 'delivery_fee_rounding';
update settings set value = 'null' where key = 'delivery_range_km';

-- flat fee ignores distance entirely
select t_assert((calc_delivery_fee('[{"distance_km": 0}]') ->> 'fee_piasters')::bigint = 2500, 'flat: zero km');
select t_assert((calc_delivery_fee('[{"distance_km": 999}]') ->> 'fee_piasters')::bigint = 2500, 'flat: huge km');

-- no range set: nothing is ever out of range (Q3 deferred)
select t_assert(not (calc_delivery_fee('[{"distance_km": 999}]') ->> 'out_of_range')::boolean,
  'no range set: never out of range');

-- additive vendor steps: base + (n-1) x 25% of base
select t_assert((calc_delivery_fee('[{"distance_km":1},{"distance_km":1},{"distance_km":1}]') ->> 'fee_piasters')::bigint = 3750,
  'additive 3 vendors = 3750 (Ali: the last figure, not the sum)');
select t_assert((calc_delivery_fee('[{"distance_km":1},{"distance_km":1},{"distance_km":1},{"distance_km":1},{"distance_km":1}]') ->> 'fee_piasters')::bigint = 5000,
  'additive 5 vendors = 5000');

-- compounding: 2500 x 1.25^2 = 3906.25, rounds down by default, up as option
update settings set value = '"compounding"' where key = 'fee_formula';
select t_assert((calc_delivery_fee('[{"distance_km":1},{"distance_km":1},{"distance_km":1}]') ->> 'fee_piasters')::bigint = 3906,
  'compounding rounds down by default (3906)');
update settings set value = '"up"' where key = 'delivery_fee_rounding';
select t_assert((calc_delivery_fee('[{"distance_km":1},{"distance_km":1},{"distance_km":1}]') ->> 'fee_piasters')::bigint = 3907,
  'compounding rounds up when the dashboard option is up (3907)');
-- an exact integer fee does not move under either rounding mode
select t_assert((calc_delivery_fee('[{"distance_km":1}]') ->> 'fee_piasters')::bigint = 2500, 'exact fee unchanged by up');
update settings set value = '"down"' where key = 'delivery_fee_rounding';
update settings set value = '"additive"' where key = 'fee_formula';

-- round helpers: other money is nearest, half up
select t_assert(round_half_up(0.5) = 1 and round_half_up(1.5) = 2 and round_half_up(2.5) = 3, 'half up on .5');
select t_assert(round_half_up(2.4999) = 2 and round_half_up(0) = 0, 'nearest otherwise');
select t_assert(round_fee(2999.99) = 2999, 'fee floor');

-- per-distance: gap boundary. Gap factor applied first: 0.76 x 1.3 = 0.988 (<= 1 km), 0.77 x 1.3 = 1.001 (> 1 km)
update settings set value = '"per_distance"' where key = 'delivery_fee_mode';
select t_assert((calc_delivery_fee('[{"distance_km":0},{"distance_km":0,"gap_km":0.76}]') ->> 'fee_piasters')::bigint = 2500 + 625,
  'gap just under 1 km (after factor): step only');
select t_assert((calc_delivery_fee('[{"distance_km":0},{"distance_km":0,"gap_km":0.77}]') ->> 'fee_piasters')::bigint
  = 2500 + 625 + floor(500 * 0.77 * 1.3)::bigint,
  'gap just over 1 km (after factor): step plus per-km on the whole gap');
-- null gap behaves as zero
select t_assert((calc_delivery_fee('[{"distance_km":0},{"distance_km":0}]') ->> 'fee_piasters')::bigint = 3125, 'null gap = step only');

-- out of range, double rule: doubles once whatever the count of far legs
update settings set value = '5' where key = 'delivery_range_km';
update settings set value = '"double"' where key = 'out_of_range_rule';
update settings set value = '"flat"' where key = 'delivery_fee_mode';
select t_assert((calc_delivery_fee('[{"distance_km":10}]') ->> 'fee_piasters')::bigint = 5000, 'double rule: flat doubled');
select t_assert((calc_delivery_fee('[{"distance_km":10},{"distance_km":10,"gap_km":0}]') ->> 'fee_piasters')::bigint = (2500 + 625) * 2,
  'double rule applies once for two far legs');
-- exactly at range (after factor) is not out of range: 5 / 1.3 km straight line is just inside
select t_assert(not (calc_delivery_fee('[{"distance_km":3.8}]') ->> 'out_of_range')::boolean, '3.8 x 1.3 = 4.94 <= 5 is in range');
select t_assert((calc_delivery_fee('[{"distance_km":3.9}]') ->> 'out_of_range')::boolean, '3.9 x 1.3 = 5.07 > 5 is out of range');
update settings set value = '"per_distance"' where key = 'out_of_range_rule';
update settings set value = '800' where key = 'out_of_range_per_km_rate';
select t_assert((calc_delivery_fee('[{"distance_km":10}]') ->> 'fee_piasters')::bigint = 2500 + 800 * (13 - 5),
  'out_of_range_per_km_rate overrides per_km_rate');

-- negative: empty legs, missing settings
do $$ begin
  begin perform calc_delivery_fee('[]'); raise exception 'NOT RAISED'; exception when others then
    if sqlerrm = 'NOT RAISED' then raise exception 'TEST FAILED: empty legs must raise'; end if; end;
end $$;
do $$ begin
  update settings set value = 'null' where key = 'base_delivery_fee';
  begin perform calc_delivery_fee('[{"distance_km":1}]'); raise exception 'NOT RAISED'; exception when others then
    if sqlerrm = 'NOT RAISED' then raise exception 'TEST FAILED: null base must raise'; end if; end;
end $$;

-- commission and rider earning (Q11-Q13): no money lost to rounding
select t_assert(calc_commission(3750, 20) = 750 and calc_rider_earning(3750, 20) = 3000, 'sample from rules section 3');
select t_assert(calc_commission(2, 25) = 1, 'commission 0.5 rounds half up to 1');
select t_assert(calc_commission(0, 25) = 0 and calc_rider_earning(0, 25) = 0, 'zero fee, zero commission');
select t_assert(calc_commission(2500, 0) = 0 and calc_rider_earning(2500, 0) = 2500, 'zero percent');
select t_assert(calc_commission(2500, 100) = 2500 and calc_rider_earning(2500, 100) = 0, '100 percent');
select t_assert(bool_and(calc_commission(f, p) + calc_rider_earning(f, p) = f
                         and calc_commission(f, p) between 0 and f), 'commission + earning = fee for a grid of fees and percents')
  from generate_series(0, 9999, 37) f, generate_series(20, 30) p;
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '2500'::jsonb where key = 'base_delivery_fee';
rollback;
