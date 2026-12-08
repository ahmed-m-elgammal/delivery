-- 0139: the settlement statement can be read for one Cairo day, or a range of
-- them, without the balance losing its meaning.
--
-- The balance stays the account's all-time balance: it is what the operator
-- settles against, and a windowed balance would invite a payout of the window
-- instead of the debt. What the window adds is its own movement, the sum of the
-- entries inside it, so "today moved -1,200" sits next to "owes 8,400" rather
-- than replacing it.
--
-- The old four-argument function is dropped rather than left beside the new
-- one: two functions of the same name make every existing call ambiguous
-- ("function admin_ledger_statement(...) is not unique"), which is the mistake
-- 0136 had to undo. The revoke and grant are re-applied for the same reason.

create or replace function admin_ledger_statement(
  p_type text,
  p_account uuid,
  p_limit int default 20,
  p_before bigint default null,
  p_from date default null,
  p_to date default null)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_size int := least(greatest(coalesce(p_limit, 20), 1), 100);
  v_from timestamptz;
  v_to timestamptz;
  v_ids bigint[];
  v_rows jsonb;
  v_more boolean;
  v_movement bigint;
begin
  perform money_require_admin();
  if p_type not in ('rider', 'vendor') then perform money_fail('invalid_type'); end if;
  if p_from is not null and p_to is not null and p_from > p_to then
    perform money_fail('invalid_period');
  end if;
  if p_from is not null then
    v_from := p_from::timestamp at time zone 'Africa/Cairo';
  end if;
  if p_to is not null then
    v_to := (p_to + 1)::timestamp at time zone 'Africa/Cairo';
  end if;

  -- one page plus the row that says whether another page exists, so has_more
  -- comes from the read itself rather than from a second count
  select array_agg(t.id order by t.id desc) into v_ids
    from (select e.id
            from ledger_entries e
           where e.account_type = p_type and e.account_id = p_account
             and (p_before is null or e.id < p_before)
             and (v_from is null or e.created_at >= v_from)
             and (v_to is null or e.created_at < v_to)
           order by e.id desc
           limit v_size + 1) t;
  v_more := coalesce(cardinality(v_ids), 0) > v_size;
  if v_more then
    v_ids := v_ids[1:v_size];
  end if;

  select coalesce(jsonb_agg(row_to_json(x)::jsonb order by x.id desc), '[]'::jsonb) into v_rows
    from (select e.id, e.entry_type, e.amount, e.note, e.created_at,
                 case when e.order_id is null then null else order_code(e.order_id) end as order_code
            from ledger_entries e
           where e.id = any (coalesce(v_ids, '{}'::bigint[]))) x;

  -- the window's own movement, over every entry inside it, not just the page
  if v_from is not null or v_to is not null then
    select coalesce(sum(e.amount), 0)::bigint into v_movement
      from ledger_entries e
     where e.account_type = p_type and e.account_id = p_account
       and (v_from is null or e.created_at >= v_from)
       and (v_to is null or e.created_at < v_to);
  end if;

  return jsonb_build_object(
    'balance', money_balance(p_type, p_account),
    'movement', v_movement,
    'has_more', v_more,
    'rows', v_rows);
end $$;

drop function if exists admin_ledger_statement(text, uuid, int, bigint);

revoke execute on function admin_ledger_statement(text, uuid, int, bigint, date, date) from public, anon;
grant execute on function admin_ledger_statement(text, uuid, int, bigint, date, date) to authenticated;
