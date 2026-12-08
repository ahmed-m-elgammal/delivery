-- 0147: rider_statement's page carries each order's own three figures.
--
-- The Done screen shows one line per order: what the rider collected on it,
-- what he earned on it, and what it leaves him owing the company. None of the
-- three can be worked out on the screen. cash_collected is written per part
-- while rider_earning is written once, on the part delivered first (0105), so
-- the rider who carries both bags of a split order has two cash rows and one
-- earning row: his own two rows are not the order. Rows carry no part_id, and a
-- page is not the whole ledger, so an order's rows can straddle the cursor.
-- Adding rows up in the widget would then disagree with the header, which is a
-- figure about his money, so the server answers it instead, from the same
-- ledger rows the header sums:
--
--   collected = sum(amount) where entry_type = 'cash_collected'
--   earned    = -sum(amount) where entry_type = 'rider_earning'
--   net       = sum(amount) where entry_type <> 'settlement'
--
-- over every row of that order on this rider's account, whatever page it is
-- on. net is the whole order rather than collected minus earned, so that
--
--   sum(net over every order) + sum(amount where order_id is null) = balance
--
-- holds for the rider's whole history, and an adjustment that lands on an
-- order (a refused part's correction, 0097) sits inside the order's figure
-- instead of being missing from the row that shows the order.
--
-- The second term is every row that belongs to no order, not only the
-- settlements: a credit written against no order is not inside any order's net,
-- so leaving it out of the identity made the identity false (a ledger with a
-- 1000 credit and a 4000 balance read 5000 against it). The screen reconciled
-- only because such a row prints its own amount; the comment was wrong and is
-- corrected here. Test 106 holds the version with the order-less rows in it.
--
-- order_id rides out beside the code: the screen draws one line per order and
-- keys that line on the id. The code is six characters a person reads, and two
-- orders sharing one would collapse into a single line.
--
-- The aggregate is scoped to the order ids on this page, so it reads the
-- rider's index range once rather than once per row, and a rider with a year
-- of history pays for the page he is looking at. A row with no order keeps
-- null in all three: a hand-in, a credit or a payout is not an order, and the
-- screen must not print a zero collection for it.
--
-- ended_at is when he finished the order: the last terminal event on his own
-- parts of it, under the same three conditions rider_order_history (0148)
-- reads. The money tab dates an order's line by it, and the history tab dates
-- the same order by it, so one order cannot appear at two different times on
-- two tabs of one phone - which is what a ledger row's own created_at did,
-- because the earning lands minutes after the delivery.
--
-- The five aggregates, the signs, the keyset and the page size are 0113's,
-- unchanged.
create or replace function rider_statement(p_limit int default 20, p_before bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
  v_sum record;
begin
  select coalesce(sum(amount), 0) as balance,
         coalesce(-sum(amount) filter (where entry_type = 'rider_earning'), 0) as earned,
         coalesce(sum(amount) filter (where entry_type = 'cash_collected'), 0) as collected,
         coalesce(-sum(amount) filter (where entry_type = 'settlement' and amount < 0), 0) as handed_in,
         coalesce(sum(amount) filter (where entry_type = 'settlement' and amount > 0), 0) as paid_out
    into v_sum
    from ledger_entries
   where account_type = 'rider' and account_id = v_uid;
  return jsonb_build_object(
    'is_online', (select coalesce(r.is_online, false) from riders r where r.user_id = v_uid),
    'balance', v_sum.balance,
    'earned', v_sum.earned,
    'collected', v_sum.collected,
    'handed_in', v_sum.handed_in,
    'paid_out', v_sum.paid_out,
    'rows', (
      with page as (
        select e.id, e.entry_type, e.amount, e.note, e.created_at, e.order_id
          from ledger_entries e
         where e.account_type = 'rider' and e.account_id = v_uid
           and (p_before is null or e.id < p_before)
         order by e.id desc
         limit least(greatest(coalesce(p_limit, 20), 1), 100)),
      per_order as (
        select g.order_id,
               coalesce(sum(g.amount) filter (where g.entry_type = 'cash_collected'), 0) as collected,
               coalesce(-sum(g.amount) filter (where g.entry_type = 'rider_earning'), 0) as earned,
               coalesce(sum(g.amount) filter (where g.entry_type <> 'settlement'), 0) as net
          from ledger_entries g
         where g.account_type = 'rider' and g.account_id = v_uid
           and g.order_id in (select p.order_id from page p where p.order_id is not null)
         group by g.order_id),
      -- every part of the order this rider carries, and whether it is finished
      his_parts as (
        select p.id, p.order_id, p.status_code,
               coalesce(ss.is_terminal, false) as is_terminal
          from order_parts p
          left join status_steps ss on ss.flow_code = p.flow_code
                                  and ss.code = p.status_code
         where p.rider_id = v_uid
           and p.fulfilment = 'delivery'
           and p.delivery_mode = 'platform_riders'
           and p.order_id in (select pg.order_id from page pg where pg.order_id is not null)),
      -- an order is finished only when every part he carries is finished, which
      -- is the same predicate rider_order_history (0148) uses. While one bag is
      -- still with him the order has no end: a date that moves when the second
      -- bag lands, across midnight if it lands late, is worse than no date.
      done_orders as (
        select hp.order_id
          from his_parts hp
         group by hp.order_id
        having bool_and(hp.is_terminal)),
      per_order_end as (
        select distinct on (hp.order_id) hp.order_id, ev.at as ended_at
          from his_parts hp
          join order_events ev on ev.part_id = hp.id
                              and ev.status_code = hp.status_code
         where hp.is_terminal
           and hp.order_id in (select d.order_id from done_orders d)
         -- the latest event in time, with the id only breaking a tie: an event
         -- can be inserted after a later one, so the highest id is not the
         -- latest moment
         order by hp.order_id, ev.at desc, ev.id desc)
      select coalesce(jsonb_agg(row_to_json(x)::jsonb order by x.id desc), '[]'::jsonb)
        from (
          select p.id, p.entry_type, p.amount, p.note, p.created_at,
                 p.order_id,
                 case when p.order_id is null then null
                      else order_code(p.order_id) end as order_code,
                 o.collected, o.earned, o.net, e.ended_at
            from page p
            left join per_order o on o.order_id = p.order_id
            left join per_order_end e on e.order_id = p.order_id) x));
end $$;

comment on function rider_statement(int, bigint) is
  'The rider''s own ledger: five all-time aggregates, plus one page of rows. '
  'Each row also carries its order''s collected, earned, net and the time he '
  'finished it (0147): null when the row has no order, and null while the order '
  'still has a bag with him.';
