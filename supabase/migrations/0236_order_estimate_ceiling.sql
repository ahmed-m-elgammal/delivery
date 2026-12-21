-- 0236: the delivery estimate stops at a ceiling instead of answering any number.
--
-- What is wrong. 0220 computes preparation plus travel for whatever pair an
-- order holds, and nothing upstream refuses a pair no rider could serve:
-- AGENTS.md Rule 6 and docs/rules-v1.md section 1, item 5 (line 106) both say an
-- order is never blocked for being out of range, and delivery_range_km has no
-- value (Q3,
-- deferred by Ali), so the fee engine's out-of-range branch does not run either.
-- A customer pin in Arish ordering from a Cairo kitchen therefore reads
-- "Estimated time: About 857 min" - honest arithmetic on an impossible pair,
-- drawn on the tracking screen as if it were a promise.
--
-- What this does. Past a ceiling the estimate answers with nothing, which is the
-- answer 0220 already gives when it cannot measure a pair (no pin, no speed, an
-- unknown preparation). The tracking screen draws no row when the string is
-- absent, so the customer sees the status steps and no number. An absent
-- estimate beats a number nobody can keep, and it is the one honest thing this
-- function can say about a pair that cannot be delivered without refusing the
-- order, which Rule 6 forbids.
--
-- The ceiling is a setting, not a constant (Rule 5): eta_max_minutes, seeded at
-- 240 and bounded 30 to 1440, editable on the dashboard's Estimates group.
--
-- Why 240 and not something smaller. The ceiling is compared against the whole
-- number, preparation included, and branch_prep_time_max (0051) lets a branch
-- set up to 120 minutes of preparation. A seed at or near 120 would take the
-- estimate away from a kitchen sitting at its own legal maximum, at any
-- distance, with stock settings - a normal slow kitchen, not the impossible pair
-- this exists for. 240 is that 120 plus about 120 minutes of travel, which is
-- roughly 38 km of straight line at eta_speed_kmh 25 with distance_factor 1.3:
-- far past any city delivery. A range set wider than that, or a slower speed,
-- can push a legitimate in-range order past 240; the number moves on the
-- dashboard and the bounds allow up to 1440.
--
-- What it does not do. It refuses no order, prices nothing, writes nothing and
-- touches no part of the fee. It decides one thing: whether the screen prints a
-- number.
--
-- Four sides. The customer loses a row that was wrong and keeps the status
-- steps; the vendor, the rider and the admin read no estimate on any screen, so
-- nothing changes for them, and the admin sets the ceiling on the settings
-- screen. The money is untouched and no order becomes possible or impossible.
--
-- An order can also sit above the ceiling for a reason that is real - a kitchen
-- with a long preparation time. The ceiling is on the whole number the customer
-- reads, not on the drive alone, because that whole number is what the screen
-- prints.

insert into settings (key, value, description)
values ('eta_max_minutes', '240'::jsonb,
        'Longest delivery the tracking screen will estimate, in minutes; past it the estimate row is left out.')
on conflict (key) do nothing;

insert into setting_rules (key, kind, min_value, max_value, options, nullable)
values ('eta_max_minutes', 'int', 30, 1440, null, false)
on conflict (key) do nothing;

-- 0220's function with the ceiling in it. Everything else is unchanged: the same
-- arithmetic, the same absent answers, the same one guard for who may read an
-- order. create or replace keeps the execute grant 0220 gave authenticated.
create or replace function order_estimate(p_order_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_customer uuid;
  v_placed_at timestamptz;
  v_point geography;
  v_speed numeric := setting_num('eta_speed_kmh');
  v_factor numeric := coalesce(setting_num('distance_factor'), 1.3);
  v_ceiling numeric := setting_num('eta_max_minutes');
  v_prep numeric;
  v_km numeric;
  v_moving int;
  v_measured int;
  v_unknown_prep int;
  v_minutes int;
begin
  select o.customer_id, o.placed_at, o.address_location
    into v_customer, v_placed_at, v_point
    from orders o
   where o.id = p_order_id;
  if not found then
    raise exception 'order_estimate:order_not_found' using errcode = 'P0001';
  end if;
  -- the customer's own order, or an admin looking at it. security definer, so
  -- this check is the whole guard: RLS is not consulted inside it.
  if v_customer is distinct from v_uid and not is_admin() then
    raise exception 'order_estimate:not_your_order' using errcode = 'P0001';
  end if;

  if v_speed is null or v_speed <= 0 or v_point is null then
    return jsonb_build_object('minutes', null, 'en', null, 'ar', null);
  end if;

  -- how many bags are still moving, how many of them can be measured, and how
  -- many of them we know nothing about: a bag whose branch has no pin (or no
  -- branch row at all) cannot be measured, and a bag still preparing whose
  -- prep_time_min is null has no preparation we can count. One of either is
  -- enough to answer with nothing.
  select count(*), count(b.location),
         count(*) filter (
           where p.ready_at is null
             and coalesce(p.needs_preparation, true)
             and p.prep_time_min is null)
    into v_moving, v_measured, v_unknown_prep
    from order_parts p
    join status_steps ss
      on ss.flow_code = p.flow_code and ss.code = p.status_code
    left join vendor_branches b on b.id = p.branch_id
   where p.order_id = p_order_id
     and p.fulfilment = 'delivery'
     and ss.kind = 'normal'
     and not ss.is_terminal;

  if v_moving = 0 or v_measured <> v_moving or v_unknown_prep > 0 then
    return jsonb_build_object('minutes', null, 'en', null, 'ar', null);
  end if;

  -- the part that decides it: the largest remaining time over the bags still
  -- moving. Every one of them has a pin now, so none is left out.
  select s.prep_min, s.km
    into v_prep, v_km
    from (
      select
        (case when p.ready_at is not null then 0
              when not coalesce(p.needs_preparation, true) then 0
              else greatest(0, p.prep_time_min
                - extract(epoch from (now()
                    - coalesce(p.accepted_at, v_placed_at))) / 60.0)
         end)::numeric as prep_min,
        (st_distance(b.location, v_point) / 1000.0)::numeric as km
        from order_parts p
        join status_steps ss
          on ss.flow_code = p.flow_code and ss.code = p.status_code
        join vendor_branches b on b.id = p.branch_id
       where p.order_id = p_order_id
         and p.fulfilment = 'delivery'
         and ss.kind = 'normal'
         and not ss.is_terminal
         and b.location is not null
    ) s
   order by s.prep_min + s.km * v_factor / v_speed * 60.0 desc
   limit 1;

  if not found then
    -- the count above makes this impossible; if it ever happens, no estimate
    -- rather than a broken one
    return jsonb_build_object('minutes', null, 'en', null, 'ar', null);
  end if;

  -- whole minutes, rounded up, and never "about 0 min": the floor is one
  v_minutes := greatest(
    1,
    ceil(v_prep + v_km * v_factor / v_speed * 60.0)::int
  );

  -- the ceiling (0236). Past it there is no estimate, in the same shape as every
  -- other absent answer, and the screen draws no row. No ceiling set means no
  -- ceiling: the row is not editable to empty (setting_rules says not nullable),
  -- but a database that never ran the seed answers as it always did.
  if v_ceiling is not null and v_minutes > v_ceiling then
    return jsonb_build_object('minutes', null, 'en', null, 'ar', null);
  end if;

  return jsonb_build_object(
    'minutes', v_minutes,
    -- the sentences the screen prints, rendered here so the number and the
    -- words around it are one decision (Q-J, 51996583). Western digits in both
    -- languages, the repo's rule since 4 Dec.
    'en', 'About ' || v_minutes || ' min',
    'ar', 'حوالي ' || ar_count_noun(
            v_minutes, 'دقيقة', 'دقيقتين', '{count} دقائق', '{count} دقيقة'),
    -- what the number is made of, so a test or a screen can say why
    'prep_min', round(v_prep, 1),
    'travel_min', round(v_km * v_factor / v_speed * 60.0, 1),
    'distance_km', round(v_km, 2));
end $$;
