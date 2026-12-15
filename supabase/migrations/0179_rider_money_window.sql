-- 0179: the rider statement's five sums, written once, over a window.
--
-- 0113 answered the cost question (one scan, five filtered aggregates) and
-- 0147 added the per-order figures, but the five sums themselves are a
-- paragraph of SQL that a second reader of the same ledger would have to copy.
-- A shift (0180) is exactly that second reader: the money one period of work
-- moved, read off the same rows. Copying the filters would let the shift card
-- and the money tab disagree about the same entry, which is the one thing a
-- rider's own money must never do.
--
-- So the sums move here, once, as rider_money_window(rider, from, to), and
-- rider_statement reads the whole account through it with no bounds. The
-- function's output is unchanged: same keys, same signs, same keyset, same page
-- (0147's body, with the aggregate block replaced by the call).
create or replace function rider_money_window(p_rider uuid, p_from timestamptz, p_to timestamptz)
returns table (balance bigint, earned bigint, collected bigint,
               handed_in bigint, paid_out bigint, net bigint)
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(sum(e.amount), 0)::bigint,
         coalesce(-sum(e.amount) filter (where e.entry_type = 'rider_earning'), 0)::bigint,
         coalesce(sum(e.amount) filter (where e.entry_type = 'cash_collected'), 0)::bigint,
         coalesce(-sum(e.amount) filter (where e.entry_type = 'settlement' and e.amount < 0), 0)::bigint,
         coalesce(sum(e.amount) filter (where e.entry_type = 'settlement' and e.amount > 0), 0)::bigint,
         coalesce(sum(e.amount) filter (where e.entry_type <> 'settlement'), 0)::bigint
    from ledger_entries e
   where e.account_type = 'rider' and e.account_id = p_rider
     and (p_from is null or e.created_at >= p_from)
     and (p_to is null or e.created_at < p_to)
$$;

comment on function rider_money_window(uuid, timestamptz, timestamptz) is
  'A rider account''s five statement figures plus its net, over one window of '
  'ledger rows; a null bound is the beginning or the present, so null bounds '
  'are the whole account. rider_statement and rider_shift_summary both read '
  'through this, so one shift cannot disagree with the money tab about the '
  'same rows.';

create or replace function rider_statement(p_limit int default 20, p_before bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
  v_sum record;
begin
  select * into v_sum from rider_money_window(v_uid, null, null);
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
      -- is the same predicate rider_order_history (0148) uses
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
         -- the latest event in time, with the id only breaking a tie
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
  'finished it (0147). The aggregates are rider_money_window over the whole '
  'account (0179), so a shift and this statement cannot disagree about the '
  'same rows.';

-- internal: the statement and the shift read it, no client calls it
revoke all on function rider_money_window(uuid, timestamptz, timestamptz) from public;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke all on function rider_money_window(uuid, timestamptz, timestamptz) from authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on function rider_money_window(uuid, timestamptz, timestamptz) from anon';
  end if;
end $$;
