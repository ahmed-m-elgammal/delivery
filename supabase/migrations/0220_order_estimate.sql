-- 0220: the delivery estimate the tracking screen has always had a line for.
--
-- What was missing. The tracking screen has drawn an "estimated time" row since
-- it was built, fed by a backend string it omits when the backend sends none
-- (packages/orders/lib/src/domain/order_tracking.dart). Nothing ever computed
-- that string, so the row has never appeared, and `eta_speed_kmh` has been
-- seeded since 0010 with no reader at all (tools/check_settings_read.py records
-- it as not live).
--
-- Q-J is already decided (docs/rules-v1.md): the estimate is the vendor's
-- preparation time plus travel time, distance x distance_factor /
-- eta_speed_kmh, shown as "about X min". This is that formula and nothing else.
--
-- What the number assumes, because it is an estimate and not a promise:
--   * distance is STRAIGHT LINE from the branch pin to the customer's pin. This
--     repo has no routing service - packages/rider/lib/src/domain/rider_stop.dart
--     says the same for the rider's own distance - so there is no road distance
--     and no traffic in it. `distance_factor` (1.3) is the one allowance for the
--     road being longer than the line, and it is the same factor the fee uses.
--   * speed is one flat setting, `eta_speed_kmh`, for every rider and every
--     hour of the day.
--   * preparation counts down from the part's own `prep_time_min`, from the
--     moment the vendor accepted it (or from placement, for a part the system
--     accepted itself, 0119). A part with `ready_at` set has finished
--     preparing whatever the clock says, so a bag the rider is already carrying
--     never adds preparation it no longer needs. A part with nothing to prepare
--     (`needs_preparation` false) needs none either.
--   * unknown preparation is unknown, not zero. `prep_time_min` is nullable and
--     is copied from the branch at placement, so a part before its vendor has
--     answered, or one from a branch that never set a prep time, carries null -
--     and counting that as zero would quote a kitchen that will take twenty
--     minutes as a four-minute drive. That part answers with nothing at all,
--     which is the same rule as a missing pin: an absent estimate beats an
--     invented one.
--   * the slowest bag decides. A two-vendor order is two kitchens and the
--     customer waits for the later one, so the answer is the largest remaining
--     time over the parts still moving - never a sum and never an average.
--   * every bag still moving has to be measurable. A branch with no pin cannot
--     be measured, and an answer that left that bag out could be shorter than
--     the truth, which is the one thing an estimate must not be: so one
--     unmeasurable bag answers with nothing at all, the same rule as a missing
--     speed or a missing pin on the address.
--
-- What it does not do: it writes nothing, it prices nothing, and it touches no
-- part of the fee. It reads two settings and the order's own rows.
--
-- Nothing to estimate answers with null, never zero: no `eta_speed_kmh` (or a
-- zero one), an order with no pin, no part still moving, or a part whose branch
-- has no pin all answer minutes null with no strings, and the screen then draws
-- no row. That is the screen's existing rule and the honest one: an invented
-- estimate is worse than no estimate.
--
-- Learning travel times from delivered orders (placed at to delivered at, against
-- the distance the order already records) is the next step in
-- docs/map-future-work-v1.md, not this change: there are not enough delivered
-- orders yet, and a flat per-kilometre figure is what Q-J asks for until there
-- are.
--
-- Errors are P0001 with 'order_estimate:<code>' so a caller maps a code and
-- never shows server text: order_not_found, not_your_order.

-- The Arabic count, in one place on the server.
--
-- The rule: the singular for 1, the dual for 2 and only 2, the plural for 3 to
-- 10, and the singular for everything else - so 11 and up, 12, 22, 102 and 112
-- included, take the singular.
--
-- It is the dashboard's rule, not a second one: web/src/lib/format.ts
-- (`formatPlural`, the `ar` branch) picks `one` for 1, `two` for 2, `few` for 3
-- to 10 and `many` for everything else, and web/src/i18n/ar-counts-plural.ts
-- holds the strings that rule selects, its `many` entries reading "{count} طلب"
-- with a comment recording that zero goes to `many` as well. The two must stay
-- in step: a change to the branches in format.ts is a change to this function in
-- the same commit, with both sides' tests.
--
-- The four strings arrive in the same `{count}` shape the dashboard's files use,
-- so a sentence can be lifted from one to the other. A SQL sentence cannot call
-- TypeScript, which is why the rule lives here as well as there rather than
-- inline in each sentence.
create or replace function ar_count_noun(
  p_count int,
  p_one text,
  p_two text,
  p_few text,
  p_many text
) returns text
language sql immutable as $$
  select case
           when p_count = 1 then p_one
           when p_count = 2 then p_two
           when p_count between 3 and 10 then replace(p_few, '{count}', p_count::text)
           else replace(p_many, '{count}', p_count::text)
         end
$$;

create or replace function order_estimate(p_order_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_customer uuid;
  v_placed_at timestamptz;
  v_point geography;
  v_speed numeric := setting_num('eta_speed_kmh');
  v_factor numeric := coalesce(setting_num('distance_factor'), 1.3);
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

-- signed-in callers only: a signed-out one has no order to read
revoke execute on function order_estimate(uuid) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function order_estimate(uuid) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function order_estimate(uuid) to authenticated;
    -- a pure helper that reads nothing: it is here so a sentence has one
    -- plural rule to call, not so it can reach any data
    grant execute on function ar_count_noun(int, text, text, text, text)
      to authenticated;
  end if;
end $grants$;
