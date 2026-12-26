-- 0353: the six-argument call still places an order.
--
-- The older call shape, which every test file and every build before the slot
-- uses, hands the call to the seven-argument function with a null slot: no
-- slot means an order for now, which is what that caller means. No defaults on
-- the seven and defaults on this one is what keeps a short call unambiguous
-- (0352).
--
-- create or replace, so it is also correct on a project that still has the old
-- function in place.

create or replace function public.place_order(create function public.place_order(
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
as $shim$
  select public.place_order(
    p_address_id, p_lines, p_promo_code, p_fulfilment, p_idempotency_key, p_note, null::timestamptz
  );
$shim$;

revoke execute on function public.place_order(uuid, jsonb, text, text, text, text) from public;

do $$
begin
  execute 'grant execute on function public.place_order(uuid, jsonb, text, text, text, text) to authenticated';
end $$;
