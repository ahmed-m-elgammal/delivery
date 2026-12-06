-- 0108: rider_statement reads the rider's ledger once, not six times.
--
-- 0103 answers balance, earned, collected, handed_in and paid_out with five
-- separate aggregate scans over the same rows, plus the page of rows itself.
-- Each scan is an index range on (account_type, account_id, created_at), so the
-- cost grows with the rider's history and is paid six times over.
--
-- One scan, five filtered aggregates. Same numbers, same signs, same fields and
-- the same page: handed_in stays -sum(settlement) for negative amounts and
-- paid_out stays sum(settlement) for positive ones, exactly as 0103 wrote them.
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
      select coalesce(jsonb_agg(row_to_json(x)::jsonb order by x.id desc), '[]'::jsonb)
        from (
          select e.id, e.entry_type, e.amount, e.note, e.created_at,
                 case when e.order_id is null then null
                      else order_code(e.order_id) end as order_code
            from ledger_entries e
           where e.account_type = 'rider' and e.account_id = v_uid
             and (p_before is null or e.id < p_before)
           order by e.id desc
           limit least(greatest(coalesce(p_limit, 20), 1), 100)) x));
end $$;
