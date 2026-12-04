-- 0071: the admin orders list with search and filters. Same keyset page as
-- admin_orders_page (0053), plus: a period (Cairo days, both ends inclusive),
-- delivery or pickup, and a text search on the order number, the customer's
-- name and the phone on the order. admin_orders_page stays as it is.
--
-- p_query is matched as plain text, anywhere in the field, not case
-- sensitive; %, _ and \ in it are not patterns. A blank query means no search.
-- Errors are P0001 with the guard's admin_orders:not_signed_in / not_admin, and
-- admin_orders:invalid_filter for a fulfilment other than delivery or pickup, a
-- period that ends before it starts, or a query over 64 characters.
create or replace function admin_orders_search(
  p_status text default null,
  p_from date default null,
  p_to date default null,
  p_fulfilment text default null,
  p_query text default null,
  p_cursor text default null,
  p_size int default 20)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_size int := least(greatest(coalesce(p_size, 20), 1), 50);
  v_from timestamptz;
  v_to timestamptz;
  v_q text := nullif(btrim(coalesce(p_query, '')), '');
  v_pat text;
  v_at timestamptz;
  v_id uuid;
  v_ids uuid[];
  v_next text;
begin
  perform admin_orders_guard();
  if (p_fulfilment is not null and p_fulfilment not in ('delivery', 'pickup'))
     or (p_from is not null and p_to is not null and p_from > p_to)
     or length(coalesce(p_query, '')) > 64 then
    raise exception using errcode = 'P0001', message = 'admin_orders:invalid_filter';
  end if;
  if p_from is not null then
    v_from := p_from::timestamp at time zone 'Africa/Cairo';
  end if;
  if p_to is not null then
    v_to := (p_to + 1)::timestamp at time zone 'Africa/Cairo';
  end if;
  if v_q is not null then
    v_pat := '%' || replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_') || '%';
  end if;
  if p_cursor is not null then
    begin
      v_at := split_part(p_cursor, '|', 1)::timestamptz;
      v_id := split_part(p_cursor, '|', 2)::uuid;
    exception when others then
      return jsonb_build_object('rows', '[]'::jsonb, 'nextCursor', null);
    end;
  end if;
  select array_agg(q.id order by q.placed_at desc, q.id desc) into v_ids
    from (select o.id, o.placed_at
            from orders o left join users c on c.id = o.customer_id
           where (p_status is null or o.derived_status = p_status)
             and (v_from is null or o.placed_at >= v_from)
             and (v_to is null or o.placed_at < v_to)
             and (p_fulfilment is null or exists (
                    select 1 from order_parts p
                     where p.order_id = o.id and p.fulfilment = p_fulfilment))
             and (v_pat is null
                  or order_code(o.id) ilike v_pat escape '\'
                  or c.display_name ilike v_pat escape '\'
                  or coalesce(nullif(o.address_phone, ''), c.phone, '') ilike v_pat escape '\')
             and (p_cursor is null or (o.placed_at, o.id) < (v_at, v_id))
           order by o.placed_at desc, o.id desc
           limit v_size + 1) q;
  v_ids := coalesce(v_ids, '{}');
  if cardinality(v_ids) > v_size then
    v_ids := v_ids[1:v_size];
    select o.placed_at::text || '|' || o.id::text into v_next
      from orders o where o.id = v_ids[v_size];
  end if;
  return jsonb_build_object(
    'rows', coalesce((select jsonb_agg(admin_order_json(x.id) order by x.ord)
                        from unnest(v_ids) with ordinality as x(id, ord)), '[]'::jsonb),
    'nextCursor', v_next);
end;
$$;

revoke execute on function admin_orders_search(text, date, date, text, text, text, int) from public, anon;
grant execute on function admin_orders_search(text, date, date, text, text, text, int) to authenticated;
