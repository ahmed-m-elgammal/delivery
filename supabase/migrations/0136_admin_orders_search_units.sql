-- 0136: the orders list can be opened on one customer, one vendor or one rider,
-- and the first page says how many orders the filter matched.
--
-- Wave 1's detail pages and the overview's day links both need this: a figure
-- that opens a list has to be checkable against that list, which needs the
-- filter to exist and the list to say how many of how many it is showing.
--
-- The unit is the order on all three: an order appears once in a vendor's list
-- even when it carries parts from three vendors, because the predicate is
-- `exists` and the row is still the order. A join would emit it once per
-- matching part, and the vendor card already names every vendor on the order.
--
-- Rider: order_parts.rider_id is the current assignment only, and the riders
-- list counts open parts by rider, so p_rider_open reproduces that number
-- through status_steps.is_terminal rather than a list of codes written here.
--
-- The total comes from the same WHERE as the page and only on the first page
-- (p_cursor is null), so a detail page can say "42 orders" without a second full
-- scan on every page after it. A legacy code search (the second pass below)
-- reports the rows it found, which is the whole of that match.
--
-- This replaces 0134's function, which carries the order_no branch; that branch
-- and the legacy second pass are unchanged here.

-- Adding parameters makes a new overload rather than replacing the function, and
-- every existing caller (p_query => ..., and the no-argument calls) then matches
-- two signatures: "function admin_orders_search(p_query => text) is not unique".
-- The old seven-argument form goes first; the new one answers all of them
-- through its defaults.
drop function if exists admin_orders_search(text, date, date, text, text, text, int);

create index if not exists order_parts_vendor_order_idx on order_parts (vendor_id, order_id);
create index if not exists order_parts_rider_order_idx on order_parts (rider_id, order_id);

create or replace function admin_orders_search(
  p_status text default null,
  p_from date default null,
  p_to date default null,
  p_fulfilment text default null,
  p_query text default null,
  p_cursor text default null,
  p_size int default 20,
  p_customer uuid default null,
  p_vendor uuid default null,
  p_rider uuid default null,
  p_rider_open boolean default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_size int := least(greatest(coalesce(p_size, 20), 1), 50);
  v_from timestamptz;
  v_to timestamptz;
  v_q text := nullif(btrim(coalesce(p_query, '')), '');
  v_pat text;
  v_no bigint;
  v_at timestamptz;
  v_id uuid;
  v_ids uuid[];
  v_next text;
  v_total bigint;
  v_legacy boolean := false;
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
    -- a whole code: MK- and the digits of a number. 18 digits is what a bigint
    -- takes; anything longer is not a code and falls through to the text search
    if v_q ~* '^mk-[0-9]{1,18}$' then
      v_no := substring(v_q from 4)::bigint;
    end if;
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
             and (p_customer is null or o.customer_id = p_customer)
             and (p_vendor is null or exists (
                    select 1 from order_parts pv
                     where pv.order_id = o.id and pv.vendor_id = p_vendor))
             and (p_rider is null or exists (
                    select 1 from order_parts pr
                    join status_steps s on s.flow_code = pr.flow_code and s.code = pr.status_code
                     where pr.order_id = o.id and pr.rider_id = p_rider
                       and (not coalesce(p_rider_open, false) or not s.is_terminal)))
             and (v_pat is null
                  or o.order_no = v_no
                  or (v_no is null and order_code_legacy(o.id) ilike v_pat escape '\')
                  or c.display_name ilike v_pat escape '\'
                  or coalesce(nullif(o.address_phone, ''), c.phone, '') ilike v_pat escape '\')
             and (p_cursor is null or (o.placed_at, o.id) < (v_at, v_id))
           order by o.placed_at desc, o.id desc
           limit v_size + 1) q;
  v_ids := coalesce(v_ids, '{}');
  -- A code from before 0134 that is all digits is also a number, and that
  -- number may belong to no order. Then the digits were a hex prefix and the
  -- order has to be found the way it was found before. A second pass, only on a
  -- miss and only on the first page, so the normal path stays one lookup on the
  -- unique index. The select is written out twice on purpose: the planner has to
  -- see one shape per pass, and an OR across both puts the scan back on the path
  -- that has an index.
  --
  -- Paging past this first page is deliberately not handled. Reaching it needs
  -- an all-digit query that matches no order_no and more than a page of orders
  -- whose pre-0134 code starts with those digits, and a link from another
  -- screen opens the first page only. The rows after the first page of such a
  -- search would come from the first pass, which found nothing.
  if cardinality(v_ids) = 0 and v_no is not null and p_cursor is null then
    select array_agg(q.id order by q.placed_at desc, q.id desc) into v_ids
      from (select o.id, o.placed_at
              from orders o left join users c on c.id = o.customer_id
             where (p_status is null or o.derived_status = p_status)
               and (v_from is null or o.placed_at >= v_from)
               and (v_to is null or o.placed_at < v_to)
               and (p_fulfilment is null or exists (
                      select 1 from order_parts p
                       where p.order_id = o.id and p.fulfilment = p_fulfilment))
               and (p_customer is null or o.customer_id = p_customer)
               and (p_vendor is null or exists (
                      select 1 from order_parts pv
                       where pv.order_id = o.id and pv.vendor_id = p_vendor))
               and (p_rider is null or exists (
                      select 1 from order_parts pr
                      join status_steps s on s.flow_code = pr.flow_code and s.code = pr.status_code
                       where pr.order_id = o.id and pr.rider_id = p_rider
                         and (not coalesce(p_rider_open, false) or not s.is_terminal)))
               and (order_code_legacy(o.id) ilike v_pat escape '\'
                    or c.display_name ilike v_pat escape '\'
                    or coalesce(nullif(o.address_phone, ''), c.phone, '') ilike v_pat escape '\')
               and (p_cursor is null or (o.placed_at, o.id) < (v_at, v_id))
             order by o.placed_at desc, o.id desc
             limit v_size + 1) q;
    v_ids := coalesce(v_ids, '{}');
    v_legacy := true;
  end if;
  -- The first page says how many orders the filter matched, from the same WHERE
  -- as the page. Later pages leave it out: they already said it once, and a
  -- count on every page is a second scan each time.
  --
  -- An unfiltered call is the default visit, /admin/orders with nothing set,
  -- and it is the one that would pay a count over the whole table on top of the
  -- page. It gets no total: the page already says whether there is more, and
  -- the line that reads the total only draws when rows are hidden. Every drill
  -- link sets at least one filter, so every link still gets its number.
  if p_cursor is null
     and (p_status is not null or v_from is not null or v_to is not null
          or p_fulfilment is not null or p_customer is not null
          or p_vendor is not null or p_rider is not null or v_pat is not null) then
    if v_legacy then
      v_total := cardinality(v_ids);
    else
      select count(*) into v_total
        from orders o left join users c on c.id = o.customer_id
       where (p_status is null or o.derived_status = p_status)
         and (v_from is null or o.placed_at >= v_from)
         and (v_to is null or o.placed_at < v_to)
         and (p_fulfilment is null or exists (
                select 1 from order_parts p
                 where p.order_id = o.id and p.fulfilment = p_fulfilment))
         and (p_customer is null or o.customer_id = p_customer)
         and (p_vendor is null or exists (
                select 1 from order_parts pv
                 where pv.order_id = o.id and pv.vendor_id = p_vendor))
         and (p_rider is null or exists (
                select 1 from order_parts pr
                join status_steps s on s.flow_code = pr.flow_code and s.code = pr.status_code
                 where pr.order_id = o.id and pr.rider_id = p_rider
                   and (not coalesce(p_rider_open, false) or not s.is_terminal)))
         and (v_pat is null
              or o.order_no = v_no
              or (v_no is null and order_code_legacy(o.id) ilike v_pat escape '\')
              or c.display_name ilike v_pat escape '\'
              or coalesce(nullif(o.address_phone, ''), c.phone, '') ilike v_pat escape '\');
    end if;
  end if;
  if cardinality(v_ids) > v_size then
    v_ids := v_ids[1:v_size];
    select o.placed_at::text || '|' || o.id::text into v_next
      from orders o where o.id = v_ids[v_size];
  end if;
  return jsonb_build_object(
    'rows', coalesce((select jsonb_agg(admin_order_json(x.id) order by x.ord)
                        from unnest(v_ids) with ordinality as x(id, ord)), '[]'::jsonb),
    'nextCursor', v_next,
    'total', v_total);
end;
$$;

-- A new signature gets the default privileges, which let anon execute it: the
-- revoke in 0071 named the seven-argument form. Without this the guard still
-- refuses the call, but the function should not be reachable by anon at all.
revoke execute on function admin_orders_search(text, date, date, text, text, text, int, uuid, uuid, uuid, boolean) from public, anon;
grant execute on function admin_orders_search(text, date, date, text, text, text, int, uuid, uuid, uuid, boolean) to authenticated;
