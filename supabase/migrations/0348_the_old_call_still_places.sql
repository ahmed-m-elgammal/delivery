-- 0348: the six-argument call still places an order.
--
-- 0345 dropped public.place_order(uuid, jsonb, text, text, text, text) and put
-- the slot on the end of the signature. The new function's last parameter has a
-- default, so a call that stops at the note ought to reach it, but every older
-- test file in supabase/tests calls the six-argument form by name and the suite
-- refused at 028_place_order.sql with
--   function "place_order(uuid, jsonb, text, text, text, text)" does not exist
-- so on this project it did not resolve. A caller that asks for the old shape
-- gets a function that exists and does the old thing: no slot, as soon as
-- possible, which is what the slot-less call means.
--
-- Nothing else here. The seven-argument function is the one that carries the
-- floor, the caps and the release time; this only hands the call to it.
-- create or replace so it is also correct on a project that still has the old
-- function in place, and on a fresh one where 0345 dropped it.

create or replace function public.place_order(
  p_address_id uuid,
  p_lines jsonb,
  p_promo_code text default null,
  p_fulfilment text default 'delivery',
  p_idempotency_key text default null,
  p_note text default null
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
