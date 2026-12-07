-- 0134: every order carries a number of its own, so the code a customer reads
-- out names one order and not a pair.
--
-- The code has been order_code(id) since 0050 and 0053: 'MK-' plus the first
-- six hex characters of the order id. Six hex characters is 16.7M values, so
-- two orders collide at about 3 in 10k, 74 in 50k and 2,682 in 300k (the
-- birthday bound). Two orders then print the same code, a code search answers
-- both, and support cannot tell from the number the customer reads out which
-- order it is.
--
-- orders.order_no is a bigint. The rows that exist now get row_number() over
-- (placed_at, id), so the oldest order is 1 and the same orders get the same
-- numbers on every database; a sequence set to max + 1 hands out the rest.
-- order_code() prints it as 'MK-' and the number padded to six digits. lpad
-- pads to the length it is given and truncates past it, so the length follows
-- the number once that is longer than six: order 1,234,567 reads as MK-1234567
-- and not as MK-123456, which would be a wrong code on the order that printed
-- it. 0134's test inserts that order and holds the line.
--
-- order_code() becomes STABLE: it reads a row now, and an IMMUTABLE function
-- that reads a table can be constant-folded within a statement, which would
-- freeze one code for the whole query. It stays SECURITY DEFINER so it answers
-- for any order id it is handed, exactly as the pure function did (the code
-- was derivable from the id before this migration, so nothing new is exposed),
-- because several of its callers run as the caller and may not see the order.
--
-- order_code_legacy() keeps the old body unchanged, so a code already on a
-- screen, in a screenshot or in a support thread still resolves by order id.
-- One limit that comes with keeping it: (10/16)^6 = 5.96% of hex prefixes are
-- all digits, and such a code is also a number. The search tries the number
-- first, so when no order carries that number the code is found the old way on
-- a second pass; when one does, the search answers that order, because nothing
-- in the text says which of the two the person meant. That is the same
-- ambiguity this migration removes everywhere else.
--
-- No data rewrite: no code is stored anywhere today (0050, 0053 and the
-- decisions log all say so), so the only rows written here are the new column.

alter table orders add column order_no bigint;

update orders o
   set order_no = n.rn
  from (select id, row_number() over (order by placed_at, id) as rn
          from orders) n
 where n.id = o.id;

alter table orders alter column order_no set not null;

-- one number, one order: the whole point of the change, and the guard that
-- keeps it true after this migration has run
create unique index orders_order_no_key on orders (order_no);

comment on column orders.order_no is
  'the order number behind order_code(): 1 for the oldest order, from the sequence after that';

create sequence orders_order_no_seq owned by orders.order_no;

-- is_called = false, so the next nextval answers max + 1 and an empty table
-- answers 1 rather than 2
select setval('orders_order_no_seq', coalesce(max(order_no), 0) + 1, false) from orders;

alter table orders alter column order_no set default nextval('orders_order_no_seq');

-- the code every screen prints
create or replace function order_code(p_order_id uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select 'MK-' || lpad(o.order_no::text, greatest(6, length(o.order_no::text)), '0')
    from orders o
   where o.id = p_order_id
$$;

-- the code that was printed before 0134, for anything already on a screen, in
-- a screenshot or in a support thread
create or replace function order_code_legacy(p_order_id uuid) returns text
language sql immutable set search_path = pg_catalog as $$
  select 'MK-' || upper(left(replace(p_order_id::text, '-', ''), 6))
$$;

-- order_code reads a row now, so it is not the pure function it was: a caller
-- outside the app could learn whether an order id exists and which number in
-- the sequence it holds. Every caller is a security definer function, which
-- runs as the owner, and no client calls it - the code arrives inside payloads
revoke execute on function order_code(uuid) from public, anon;

-- 0071's search, with the number added. A query of MK- and digits is matched on
-- orders.order_no, which is the unique index, so it is a lookup instead of the
-- hex prefix scan over every order that a code search did before. Anything
-- else keeps the old hex ilike, now through the immutable legacy function, so
-- a code from before 0134 still finds its order. The legacy path is skipped
-- when the query parsed: an OR would put the scan back on the parsed path.
--
-- A partial code is the number those digits spell, so MK-00012 finds order 12
-- rather than a list of orders whose code starts that way. No prefix search
-- over numeric codes existed to lose: before this, a code was hex.
--
-- Grants are untouched: CREATE OR REPLACE keeps them, and 0071 set them.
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
  v_no bigint;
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
               and (order_code_legacy(o.id) ilike v_pat escape '\'
                    or c.display_name ilike v_pat escape '\'
                    or coalesce(nullif(o.address_phone, ''), c.phone, '') ilike v_pat escape '\')
               and (p_cursor is null or (o.placed_at, o.id) < (v_at, v_id))
             order by o.placed_at desc, o.id desc
             limit v_size + 1) q;
    v_ids := coalesce(v_ids, '{}');
  end if;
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
