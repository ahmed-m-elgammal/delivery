-- 0013: server-side fee engine (tasks 0.16, 0.20; rules-v1 sections 1 and 3)
-- Money is integer piasters. Other money rounds nearest, half up [AGREED].
-- The delivery fee rounds down by default, up as a dashboard setting, once at
-- the end [AGREED].

create or replace function round_half_up(p_amount numeric) returns bigint
language sql immutable as $$
  select round(p_amount)::bigint
$$;

create or replace function round_fee(p_amount numeric) returns bigint
language plpgsql stable as $$
begin
  if setting_text('delivery_fee_rounding') = 'up' then
    return ceil(p_amount)::bigint;
  end if;
  return floor(p_amount)::bigint;
end;
$$;

-- p_legs: jsonb array in cart order, one entry per vendor part:
--   [{"distance_km": 2.0, "gap_km": null}, {"distance_km": 3.0, "gap_km": 0.8}]
-- distance_km = straight-line km from that vendor's branch to the customer pin
-- gap_km      = straight-line km from the previous vendor's branch (leg 1: null)
-- All distances are multiplied by the distance_factor setting (1.3) [AGREED].
create or replace function calc_delivery_fee(p_legs jsonb) returns jsonb
language plpgsql stable as $$
declare
  v_n int := jsonb_array_length(p_legs);
  v_leg jsonb;
  v_factor numeric := coalesce(setting_num('distance_factor'), 1.3);
  v_mode text := coalesce(setting_text('delivery_fee_mode'), 'flat');
  v_base numeric := setting_num('base_delivery_fee');
  v_rate numeric := setting_num('per_km_rate');
  v_pct numeric := setting_num('extra_vendor_fee_pct') / 100.0;
  v_formula text := coalesce(setting_text('fee_formula'), 'additive');
  v_gap_km numeric := coalesce(setting_num('vendor_gap_km'), 1);
  v_range numeric := setting_num('delivery_range_km'); -- null until Q3 is set
  v_rule text := coalesce(setting_text('out_of_range_rule'), 'per_distance');
  v_out_rate numeric := coalesce(setting_num('out_of_range_per_km_rate'),
                                 setting_num('per_km_rate'));
  v_first numeric;
  v_steps numeric := 0;
  v_gap_extra numeric := 0;
  v_range_extra numeric := 0;
  v_out_count int := 0;
  v_fee numeric;
  v_km numeric;
  v_gap numeric;
  i int;
begin
  if v_n is null or v_n = 0 then
    raise exception 'calc_delivery_fee: at least one leg is required';
  end if;
  if v_base is null or (v_mode = 'per_distance' and v_rate is null) then
    raise exception 'calc_delivery_fee: base_delivery_fee and per_km_rate settings are required';
  end if;

  -- first vendor: flat base, or base plus per-km rate on its distance to the
  -- customer (minimum fee is the flat base) [AGREED, Q2, Q45]
  v_km := ((p_legs -> 0 ->> 'distance_km')::numeric) * v_factor;
  if v_mode = 'flat' then
    v_first := v_base;
  else
    v_first := greatest(v_base, v_base + v_rate * v_km);
  end if;

  -- each added vendor: +extra_vendor_fee_pct of the base [AGREED];
  -- beyond vendor_gap_km between vendors, the per-km rate on the gap beyond
  -- the free gap, plus the step [AGREED, Q45; gap-minus-free-gap is MY PICK]
  for i in 2 .. v_n loop
    v_leg := p_legs -> (i - 1);
    v_steps := v_steps + v_base * v_pct;
    if v_mode = 'per_distance' then
      v_gap := (coalesce(v_leg ->> 'gap_km', '0'))::numeric * v_factor;
      if v_gap > v_gap_km then
        v_gap_extra := v_gap_extra + v_rate * (v_gap - v_gap_km);
      end if;
    end if;
  end loop;

  if v_formula = 'compounding' then
    -- spec example: base 2500, 25%, 3 vendors -> 3906.25 -> 3906 rounded down
    v_fee := v_first * power(1 + v_pct, v_n - 1) + v_gap_extra;
  else
    v_fee := v_first + v_steps + v_gap_extra;
  end if;

  -- out of range: never blocked; extra once per out-of-range leg, added after
  -- the vendor steps, never multiplied by them (Q6, Q44). No range set means
  -- nothing counts as out of range (Q3 deferred by Ali).
  if v_range is not null then
    for i in 1 .. v_n loop
      v_leg := p_legs -> (i - 1);
      v_km := ((v_leg ->> 'distance_km')::numeric) * v_factor;
      if v_km > v_range then
        v_out_count := v_out_count + 1;
        if v_rule = 'per_distance' then
          v_range_extra := v_range_extra + v_out_rate * (v_km - v_range);
        end if;
      end if;
    end loop;
    if v_rule = 'double' and v_out_count > 0 then
      v_fee := v_fee * 2;
    else
      v_fee := v_fee + v_range_extra;
    end if;
  end if;

  return jsonb_build_object(
    'fee_piasters', round_fee(v_fee),
    'mode', v_mode,
    'formula', v_formula,
    'vendors', v_n,
    'out_of_range', v_out_count > 0,
    'out_of_range_legs', v_out_count,
    'unrounded', v_fee
  );
end;
$$;

-- commission is taken from the original (full) fee, even when a platform promo
-- covers the fee (Q13). Commission is other money: nearest, half up.
create or replace function calc_commission(p_fee bigint, p_pct numeric) returns bigint
language sql immutable as $$
  select round(p_fee * p_pct / 100.0)::bigint
$$;

-- rider earning = delivery fee minus the commission (Q11)
create or replace function calc_rider_earning(p_fee bigint, p_pct numeric) returns bigint
language sql immutable as $$
  select p_fee - calc_commission(p_fee, p_pct)
$$;
