-- 0148: the rider's history, one page of orders at a time.
--
-- The rider home has three tabs: the live deliveries, the money, and what he
-- has finished. The first is rider_orders (0111), which deliberately returns
-- only non-terminal parts so a rider with hundreds of delivered ones does not
-- pay for a card per finished delivery on every poll, and the second is
-- rider_statement (0147). Neither of them is a history: rider_orders drops a
-- part the moment it is terminal, and a ledger row is money, with no status and
-- no time the delivery ended.
--
-- So this is the third read: the orders the caller finished, newest first, with
-- the order's code, the status it ended in and the time it ended. No amounts at
-- all - what a delivery was worth is the money tab's question, and a second
-- money figure here would be the same fact said twice, in a place a rider reads
-- for something else.
--
-- One row per order, not per part. A two-vendor order is two parts, and the
-- rider who carried both bags would otherwise see his order printed twice with
-- the same code, which reads as a bug and is not how he counts a day's work.
--
-- An order is in the history only when every part of it he carries is terminal.
-- One bag delivered while the second is still on the way is not a finished
-- order, and listing it as delivered would tell him a delivery he is still
-- riding is behind him. The row is dated by the last terminal event on his own
-- parts of the order, which is the same event 0147 dates the money tab's line
-- by, so one order cannot show two times on two tabs of one phone.
--
-- The page is keyed on that order_events row, a bigserial: stable, and the
-- same key the cursor uses (p_before). It is NOT monotonic with time - an event
-- can be written after a later one - so the row's time is taken from the latest
-- `at`, never from the highest id. An order
-- whose terminal event is missing is left out rather than shown with a null
-- time, because a record with no time is not a record a rider can place.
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
      with his_parts as (
        select p.id, p.order_id, p.status_code,
               ss.is_terminal
          from order_parts p
          join status_steps ss on ss.flow_code = p.flow_code
                              and ss.code = p.status_code
         where p.rider_id = v_uid
           and p.fulfilment = 'delivery'
           and p.delivery_mode = 'platform_riders'),
      done_orders as (
        select hp.order_id from his_parts hp
         group by hp.order_id
        having bool_and(hp.is_terminal)),
      finished as (
        -- one row per order: the last terminal event on his own parts of it,
        -- and the status that event left the part in
        select distinct on (hp.order_id)
               hp.order_id, ev.id as event_id, ev.at, hp.status_code
          from his_parts hp
          join order_events ev on ev.part_id = hp.id
                              and ev.status_code = hp.status_code
         where hp.is_terminal
           and hp.order_id in (select d.order_id from done_orders d)
         -- the latest event in time, with the id only breaking a tie: an event
         -- can be inserted after a later one, so the highest id is not the
         -- latest moment
         order by hp.order_id, ev.at desc, ev.id desc)
      select jsonb_agg(row_to_json(x)::jsonb order by x.id desc)
        from (
          select f.event_id as id, order_code(f.order_id) as order_code,
                 f.status_code, f.at
            from finished f
           where p_before is null or f.event_id < p_before
           order by f.event_id desc
           limit least(greatest(coalesce(p_limit, 20), 1), 100)) x), '[]'::jsonb));
end $$;

comment on function rider_order_history(int, bigint) is
  'The caller''s finished orders, newest first: one row per order, with the '
  'order code, the terminal status and the time the last of his parts ended. '
  'An order with a part still live is not in it. Keyed and paged on that '
  'order_events id. No amounts.';

revoke execute on function rider_order_history(int, bigint) from public, anon;
grant execute on function rider_order_history(int, bigint) to authenticated;
