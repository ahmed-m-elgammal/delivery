-- 0148: the rider's history, one page at a time.
--
-- The rider home has three tabs: the live deliveries, the money, and what he
-- has finished. The first is rider_orders (0111), which deliberately returns
-- only non-terminal parts so a rider with hundreds of delivered ones does not
-- pay for a card per finished delivery on every poll, and the second is
-- rider_statement (0147). Neither of them is a history: rider_orders drops a
-- part the moment it is terminal, and a ledger row is money, with no status and
-- no time the delivery ended.
--
-- So this is the third read: the parts the caller carried that reached a
-- terminal status, newest first, with the order's code, the status it ended in
-- and the time it ended. No amounts at all - what a delivery was worth is the
-- money tab's question, and a second money figure here would be the same fact
-- said twice, in a place a rider reads for something else.
--
-- The page is keyed on the order_events row that carried the part into its
-- terminal status, which is a bigserial: stable, monotonic with time, and the
-- same key the cursor uses (p_before). A part whose terminal event is missing
-- is left out rather than shown with a null time, because a record with no time
-- is not a record a rider can place.
create or replace function rider_order_history(p_limit int default 20, p_before bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  if not exists (select 1 from user_roles ur where ur.user_id = v_uid
                  and ur.role = 'rider' and ur.status = 'approved') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'rows', coalesce((
      with finished as (
        select p.id as part_id, p.order_id, p.status_code,
               -- the event that put the part in the status it is in now: the
               -- last one written for that status
               (select max(ev.id) from order_events ev
                 where ev.part_id = p.id and ev.status_code = p.status_code) as event_id,
               (select max(ev.at) from order_events ev
                 where ev.part_id = p.id and ev.status_code = p.status_code) as at
          from order_parts p
          join status_steps ss on ss.flow_code = p.flow_code
                              and ss.code = p.status_code
         where p.rider_id = v_uid and ss.is_terminal
           and p.fulfilment = 'delivery'
           and p.delivery_mode = 'platform_riders')
      select jsonb_agg(row_to_json(x)::jsonb order by x.id desc)
        from (
          select f.event_id as id, f.part_id, order_code(f.order_id) as order_code,
                 f.status_code, f.at
            from finished f
           where f.event_id is not null
             and (p_before is null or f.event_id < p_before)
           order by f.event_id desc
           limit least(greatest(coalesce(p_limit, 20), 1), 100)) x), '[]'::jsonb));
end $$;

comment on function rider_order_history(int, bigint) is
  'The caller''s finished deliveries, newest first: order code, terminal status '
  'and the time it ended. Keyed and paged on the order_events id. No amounts.';

revoke execute on function rider_order_history(int, bigint) from public, anon;
grant execute on function rider_order_history(int, bigint) to authenticated;
