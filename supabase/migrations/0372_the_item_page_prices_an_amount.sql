-- 0372: the item page prices a weighed amount, from the same resolver.
--
-- A sold-by-weight item's page shows the amounts the vendor sells (125 g, 500 g,
-- 1 kg) and what the chosen one costs. That number has to be the cart's number
-- and the order's number, or the customer reads one price and pays another. So
-- this function no longer does its own arithmetic: it asks place_order_lines -
-- the one resolver the quote and the order both use (0369) - with a single line,
-- and returns that row in the shape the item page already reads.
--
-- The fourth argument is the amount. It has no default overload conflict because
-- the three-argument function is dropped first: a call naming three arguments
-- reaches this one and leaves the amount null, which is a plain line.
--
-- A weighed line that cannot be priced raises the same codes the quote raises,
-- with this function's prefix (price_item_line:weight_amount_required and so on),
-- so the page says the same sentence the cart would.

drop function if exists price_item_line(uuid, uuid[], int);

create or replace function price_item_line(
  p_variant_id uuid,
  p_option_ids uuid[] default '{}',
  p_quantity int default 1,
  p_weight_option_id uuid default null
) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_qty int := greatest(coalesce(p_quantity, 1), 1);
  v_line order_line_row;
  v_options_total bigint := 0;
  v_weight_error text;
begin
  if p_variant_id is null then
    raise exception using errcode = 'P0001', message = 'price_item_line:invalid_lines';
  end if;
  -- definer so it can reach the internal resolver; the visibility check below
  -- is what stops it answering about a draft vendor or a deleted item
  if not catalog_variant_visible(p_variant_id) then
    raise exception using errcode = 'P0001', message = 'price_item_line:item_not_found';
  end if;

  select * into v_line
    from place_order_lines(jsonb_build_array(jsonb_build_object(
           'variant_id', p_variant_id,
           'quantity', v_qty,
           'options', to_jsonb(coalesce(p_option_ids, '{}'::uuid[])),
           'weight_option_id', p_weight_option_id))) l;
  if v_line.variant_id is null or not v_line.found then
    raise exception using errcode = 'P0001', message = 'price_item_line:item_not_found';
  end if;
  if v_line.options_error is not null then
    raise exception using errcode = 'P0001',
      message = 'price_item_line:' || v_line.options_error;
  end if;
  if v_line.weight_error is not null then
    raise exception using errcode = 'P0001',
      message = 'price_item_line:' || v_line.weight_error;
  end if;

  select coalesce(sum((o ->> 'price')::bigint), 0) into v_options_total
    from jsonb_array_elements(v_line.options) o;

  -- the quantity is the server's too: the screen shows what the line costs, and
  -- multiplying is the server's job, not the app's
  return jsonb_build_object(
    'variant_id', p_variant_id,
    'item_id', v_line.item_id,
    'vendor_id', v_line.vendor_id,
    'available', v_line.available,
    'base_price', v_line.unit_price - v_options_total,
    'options_total', v_options_total,
    'unit_price', v_line.unit_price,
    'options', v_line.options,
    'item_name', v_line.item_name,
    'variant_label', v_line.variant_label,
    'sold_by_weight', v_line.by_weight,
    'weight_option_id', v_line.weight_option_id,
    'ordered_grams', v_line.ordered_grams,
    'price_per_kg', v_line.price_per_kg,
    'quantity', v_qty,
    'line_total', v_line.unit_price * v_qty);
end $$;

revoke all on function price_item_line(uuid, uuid[], int, uuid) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    grant execute on function price_item_line(uuid, uuid[], int, uuid) to anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function price_item_line(uuid, uuid[], int, uuid) to authenticated;
  end if;
end $grants$;
