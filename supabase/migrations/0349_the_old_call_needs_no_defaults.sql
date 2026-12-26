-- 0349: the six-argument call again, without defaults this time.
--
-- 0348 put the old six-argument signature back so the older test files could
-- call it, and gave it the same defaults the original had. With the
-- seven-argument function also defaulting its tail, a short call no longer
-- picked a winner and the suite stopped at 028_place_order.sql with
--   function place_order(unknown, jsonb) is not unique
-- A two-argument call can reach either function by filling defaults, and
-- Postgres refuses rather than guess.
--
-- So the old signature keeps its parameters but drops their defaults: a call
-- that names six arguments matches it exactly, a call with fewer only fits the
-- seven-argument function, and neither is ambiguous. 0348 stays as recorded;
-- this replaces what it created.
--
-- The drop is what makes that possible: create or replace cannot take a default
-- away from a parameter that already has one, so the shim 0348 made has to go
-- before this one can be made. Nothing else calls it, and it is a hand-off.

drop function if exists public.place_order(uuid, jsonb, text, text, text, text);

create or replace function public.place_order(
  p_address_id uuid,
  p_lines jsonb,
  p_promo_code text,
  p_fulfilment text,
  p_idempotency_key text,
  p_note text
) returns uuid
language sql
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select public.place_order(
    p_address_id, p_lines, p_promo_code, p_fulfilment, p_idempotency_key, p_note, null::timestamptz
  );
$function$;

revoke execute on function public.place_order(uuid, jsonb, text, text, text, text) from public;

do $$
begin
  execute 'grant execute on function public.place_order(uuid, jsonb, text, text, text, text) to authenticated';
exception when undefined_object then
  null;
end $$;
