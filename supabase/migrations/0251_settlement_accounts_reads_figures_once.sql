-- 0251: the settlements list asks for a shift's figures only when there is a
-- shift to ask about.
--
-- 0248 put the figures on the admin's row with
--
--   left join lateral shift_money(sh.id) f on sh.id is not null
--
-- A left join's ON clause is checked after the lateral runs, so that condition
-- never stopped the call: every rider row asked shift_money for its figures,
-- including the riders whose newest closed unsettled shift is null - which, in
-- the launch seed, is every rider, because the 24 shifts there are all still
-- running. 0250 made each of those calls cheap but not free, and perf-budgets
-- still measured the list at 125.3 ms against its 55 ms budget (13.5 ms before
-- 0248, 151.9 ms with it).
--
-- The row is now assembled in two steps: `offered` picks the shift per rider,
-- and `figures` reads the figures for the shifts that exist and nothing for
-- the rest, joined back by shift id. The arithmetic is untouched - still
-- shift_money, still one place a period's figures are written - and the answer
-- is the same jsonb, key for key, for both types.
create or replace function admin_settlement_accounts(p_type text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform money_require_admin();
  if p_type = 'rider' then
    return coalesce((
      with offered as (
        select r.user_id, u.display_name, coalesce(b.bal, 0) as bal, s.at as last_at,
               sh.id as shift_id, sh.started_at, sh.ended_at
          from riders r
          join users u on u.id = r.user_id
          left join (select account_id, sum(amount) bal from ledger_entries
                      where account_type = 'rider' group by account_id) b on b.account_id = r.user_id
          left join (select account_id, max(settled_at) at from settlements
                      where account_type = 'rider' group by account_id) s on s.account_id = r.user_id
          -- the shift waiting to be settled: the newest one that has closed and
          -- has no settlement yet. A running period is not offered, because its
          -- figures still move and admin_settle_shift refuses it (shift_open).
          left join lateral (select s2.id, s2.started_at, s2.ended_at from shifts s2
                              where s2.rider_id = r.user_id and s2.ended_at is not null
                                and not exists (select 1 from settlements st2 where st2.shift_id = s2.id)
                              order by s2.ended_at desc limit 1) sh on true
         where r.vendor_id is null),
      -- only the shifts that exist are read: a rider with nothing to settle
      -- costs no ledger scan at all
      figures as (
        select o.shift_id, f.orders, f.collected, f.earned, f.net
          from offered o
          cross join lateral shift_money(o.shift_id) f
         where o.shift_id is not null)
      select jsonb_agg(jsonb_build_object(
        'account_id', o.user_id, 'name', jsonb_build_object('en', o.display_name, 'ar', o.display_name),
        'balance', o.bal, 'last_settled_at', o.last_at,
        'shift', case when o.shift_id is null then null else jsonb_build_object(
          'id', o.shift_id, 'started_at', o.started_at, 'ended_at', o.ended_at,
          'orders', coalesce(f.orders, 0), 'collected', coalesce(f.collected, 0),
          'earned', coalesce(f.earned, 0), 'net', coalesce(f.net, 0)) end)
        order by o.bal desc, o.display_name)
        from offered o
        left join figures f on f.shift_id = o.shift_id), '[]'::jsonb);
  elsif p_type = 'vendor' then
    return coalesce((
      select jsonb_agg(jsonb_build_object(
        'account_id', v.id, 'name', v.name,
        'balance', coalesce(b.bal, 0), 'last_settled_at', s.at) order by coalesce(b.bal, 0) desc, v.slug)
      from vendors v
      left join (select account_id, sum(amount) bal from ledger_entries
                  where account_type = 'vendor' group by account_id) b on b.account_id = v.id
      left join (select account_id, max(settled_at) at from settlements
                  where account_type = 'vendor' group by account_id) s on s.account_id = v.id), '[]'::jsonb);
  end if;
  perform money_fail('invalid_type');
  return null;
end $$;
