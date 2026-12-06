-- 0107: admin_list_riders counts every rider's open parts in one pass.
--
-- 0053 asks for each rider's active order count with a correlated subquery that
-- joins status_steps row by row. On 500 riders with 600 parts each that is 500
-- index scans and 300,000 status_steps probes: 226 ms to draw the dispatch
-- board's rider picker.
--
-- The same number, counted once. The non-terminal codes are read from
-- status_steps, not written into the query (order status is data, AGENTS.md
-- rule 6), and the count is grouped by rider_id so each part is looked at once.
-- Riders with no open part are left joined back as 0.
--
-- Output is unchanged: same riders, same order, same fields.
create or replace function admin_list_riders() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform admin_orders_guard();
  return coalesce((
    with terminal as (
      select coalesce(array_agg(ss.code), '{}') as codes
        from status_steps ss where ss.is_terminal),
    open_parts as (
      select p.rider_id, count(*) as cnt
        from order_parts p, terminal t
       where p.rider_id is not null
         and p.status_code <> all (t.codes)
       group by p.rider_id)
    select jsonb_agg(jsonb_build_object(
             'id', r.user_id,
             'name', coalesce(u.display_name, ''),
             'phone', coalesce(u.phone, ''),
             'online', r.is_online,
             'activeOrders', coalesce(op.cnt, 0))
           order by r.is_online desc, u.display_name, r.user_id)
      from riders r
      join users u on u.id = r.user_id
      left join open_parts op on op.rider_id = r.user_id
     where r.vendor_id is null
       and exists (select 1 from user_roles ur
                    where ur.user_id = r.user_id and ur.role = 'rider' and ur.status = 'approved')),
    '[]'::jsonb);
end;
$$;
