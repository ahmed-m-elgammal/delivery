-- 0201: the admin can find the orders waiting on a phone call.
--
-- A flagged customer's order is placed on hold (Q27): orders.needs_confirmation_call
-- is set at placement, the parts become is_held (0025), and the vendor board, the
-- vendor's own RLS and the admin stuck list all skip them (0129:103). 0198 gave the
-- card a way to release one. Nothing showed an admin which orders were held: the
-- only way to find one was to page the whole list and read the cards, and the
-- dashboard's held figure (kpi_order_held, 0068) had nowhere to lead.
--
-- One read with a cursor, the same shape and order as admin_orders_page: newest
-- first, 'placed_at|id' cursor, so a link opens the complete held list however
-- many pages of ordinary orders sit around it. "Held" is exactly the predicate
-- the KPI counts (needs_confirmation_call and call_confirmed_at is null), plus the
-- open-order guard admin_open_orders uses, so a cancelled held order is not offered
-- a release button it cannot honour.

create or replace function admin_held_orders(p_cursor text default null, p_size int default 20)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_size int := least(greatest(coalesce(p_size, 20), 1), 50);
  v_at timestamptz;
  v_id uuid;
  v_ids uuid[];
  v_next text;
begin
  perform admin_orders_guard();
  if p_cursor is not null then
    begin
      v_at := split_part(p_cursor, '|', 1)::timestamptz;
      v_id := split_part(p_cursor, '|', 2)::uuid;
    exception when others then
      return jsonb_build_object('rows', '[]'::jsonb, 'nextCursor', null);
    end;
  end if;
  select array_agg(q.id order by q.placed_at desc, q.id desc) into v_ids
    from (select o.id, o.placed_at from orders o
           where o.needs_confirmation_call
             and o.call_confirmed_at is null
             and (o.derived_status is null
                  or not exists (select 1 from status_steps ss
                                  where ss.code = o.derived_status and ss.is_terminal))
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
    'nextCursor', v_next,
    -- how many held orders there are, from the same predicate as the rows: the
    -- dashboard figure and the list it opens cannot disagree, and a first page
    -- of one row is enough to read it
    'total', (select count(*) from orders o
               where o.needs_confirmation_call
                 and o.call_confirmed_at is null
                 and (o.derived_status is null
                      or not exists (select 1 from status_steps ss
                                      where ss.code = o.derived_status and ss.is_terminal))));
end;
$$;

comment on function admin_held_orders(text, int) is
  'The orders waiting on a confirmation call, newest first with a cursor: the same rows kpi_order_held counts, so the dashboard figure can open them (0201).';

revoke execute on function admin_held_orders(text, int) from public;
grant execute on function admin_held_orders(text, int) to authenticated;
