-- 0215: the admin's side of a refusal - the list, the policy, and the waiver.
--
-- Three reads and three writes, all admin only, all through admin_orders_guard
-- (0053) so the failure codes are the ones the orders screens already word.
--
-- 1. admin_refusals_list: who, why, what it cost and who paid, one row per
--    decision. The amounts and the payers are the ones stamped on the decision
--    row when it was made, not a re-derivation: a policy change tomorrow must
--    not rewrite what yesterday cost.
--
--    The row carries orders.derived_status as a summary, because the dashboard
--    needs one word to put beside the order number. It is the cache 0026 writes
--    (kind 'cancel' collapses to 'cancelled'), it is never the decision, and
--    nothing on this screen filters, groups or keys on it: a decision belongs to
--    the part, and the part's own status_code is the truth.
--
-- 2. admin_refusal_policy / admin_set_refusal_payer: the map 0212 seeds empty.
--    It is an exception table over the item rule, so "the platform absorbs
--    everything" is two wildcard rows, and "the rider pays for theft" is one
--    row keyed on the theft reason. Every write is audited, and the settings
--    machinery is not used on purpose: setting_value_ok (0049:74-99) has no
--    branch that can validate a map, and a row here is checked by foreign keys
--    against the real reason codes and the real payer accounts.
--
-- 3. admin_waive_customer: place_order refuses a customer with any positive
--    balance (0035:96-100) and nothing in the money screens can clear one -
--    admin_settle takes rider and vendor only (0059:180-200). So a refusal that
--    charges a customer locks them out of ordering for good. This is the
--    waiver: one append-only adjustment against the customer, capped at the
--    balance, with an audit row.
--
-- admin_record_refusal keeps its name and its audit action, because the
-- dashboard's audit page groups on it, but it is now a thin wrapper over
-- order_part_outcome (0214) that takes a reason code instead of free text. The
-- free text went where it belongs: audit_log.diff, which only an admin reads.

create or replace function admin_refusals_list(
  p_from date default null,
  p_to date default null,
  p_limit int default 50,
  p_before timestamptz default null
) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_limit int := least(greatest(coalesce(p_limit, 50), 1), 200);
  v_day date := (now() at time zone 'Africa/Cairo')::date;
  v_from timestamptz;
  v_to timestamptz;
  v_rows jsonb;
  v_total bigint;
begin
  perform admin_orders_guard();
  v_from := (coalesce(p_from, v_day - 29))::timestamp at time zone 'Africa/Cairo';
  v_to := ((coalesce(p_to, v_day)) + 1)::timestamp at time zone 'Africa/Cairo';

  with base as (
    select o.id, o.at, o.outcome, o.reason_code, o.actor_role,
           o.fee_piasters, o.food_piasters, o.returnable_piasters,
           o.payer_fee, o.payer_food, o.payer_returnable,
           p.id as part_id, p.vendor_id,
           ord.id as order_id, order_code(ord.id) as code,
           ord.derived_status, ord.customer_id,
           ord.customer_id,
           cu.display_name as customer_name,
           v.name as vendor_name,
           au.display_name as actor_name
      from part_outcomes o
      join order_parts p on p.id = o.part_id
      join orders ord on ord.id = o.order_id
      left join users cu on cu.id = ord.customer_id
      left join vendors v on v.id = p.vendor_id
      left join users au on au.id = o.actor_id
     where o.at >= v_from and o.at < v_to
       and (p_before is null or o.at < p_before)
  )
  select (select count(*) from base),
         coalesce(jsonb_agg(jsonb_build_object(
           'outcome_id', b.id,
           'at', b.at,
           'outcome', b.outcome,
           'reason', b.reason_code,
           'actor_role', b.actor_role,
           'actor_name', coalesce(b.actor_name, ''),
           'part_id', b.part_id,
           'order_id', b.order_id,
           'order_code', b.code,
           'derived_status', b.derived_status,
           'customer_id', b.customer_id,
           'customer_name', coalesce(b.customer_name, ''),
           'vendor_name', b.vendor_name,
           'fee_piasters', b.fee_piasters,
           'food_piasters', b.food_piasters,
           'returnable_piasters', b.returnable_piasters,
           'payer_fee', b.payer_fee,
           'payer_food', b.payer_food,
           'payer_returnable', b.payer_returnable) order by b.at desc, b.id), '[]'::jsonb)
    into v_total, v_rows
    from (select * from base order by at desc, id limit v_limit) b;

  return jsonb_build_object('from', v_from, 'to', v_to, 'limit', v_limit,
                            'total', v_total, 'rows', v_rows, 'server_time', now());
end $$;

comment on function admin_refusals_list(date, date, int, timestamptz) is
  'One row per refusal decision in a Cairo day range, newest first: reason, actor, the three cost amounts and the payer of each, as stamped when the decision was made. derived_status is the order''s summary only; the decision is the part''s.';

create or replace function admin_refusal_policy() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform admin_orders_guard();
  return jsonb_build_object(
    'reasons', (select coalesce(jsonb_agg(jsonb_build_object(
                  'code', r.code, 'name', r.name, 'actors', r.actors,
                  'sort', r.sort) order by r.sort, r.code), '[]'::jsonb)
                  from refusal_reasons r),
    'payers', (select coalesce(jsonb_agg(jsonb_build_object(
                 'code', p.code, 'name', p.name, 'sort', p.sort) order by p.sort), '[]'::jsonb)
                 from refusal_payers p),
    'rules', (select coalesce(jsonb_agg(jsonb_build_object(
                'id', x.id, 'reason', x.reason_code, 'cost_line', x.cost_line,
                'item_class', x.item_class, 'payer', x.payer,
                'updated_at', x.updated_at) order by x.cost_line, x.reason_code nulls first), '[]'::jsonb)
                from refusal_payer_rules x),
    -- what an empty map means, in the server's own words, so the screen can
    -- show the default beside the exceptions instead of guessing at it
    'default', jsonb_build_object(
      'delivery_fee', 'customer', 'food_non_returnable', 'customer',
      'food_returnable', 'none'));
end $$;

create or replace function admin_set_refusal_payer(
  p_reason text,
  p_cost_line text,
  p_item_class text default 'any',
  p_payer text default null,
  p_note text default null
) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_id uuid;
begin
  if p_cost_line is null or p_cost_line not in ('delivery_fee', 'food') then
    raise exception using errcode = 'P0001', message = 'refusal_policy:invalid_cost_line';
  end if;
  if coalesce(p_item_class, 'any') not in ('returnable', 'non_returnable', 'any') then
    raise exception using errcode = 'P0001', message = 'refusal_policy:invalid_item_class';
  end if;
  if v_reason is not null and not exists (select 1 from refusal_reasons where code = v_reason) then
    raise exception using errcode = 'P0001', message = 'refusal_policy:unknown_reason';
  end if;
  if length(coalesce(p_note, '')) > 200 then
    raise exception using errcode = 'P0001', message = 'refusal_policy:note_too_long';
  end if;

  if p_payer is null then
    -- clearing a rule puts the spec back for that triple
    delete from refusal_payer_rules
     where reason_code is not distinct from v_reason
       and cost_line = p_cost_line
       and item_class = coalesce(p_item_class, 'any');
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'admin_set_refusal_payer', 'refusal_payer_rules', v_reason,
            jsonb_build_object('cleared', true, 'reason', v_reason,
                               'cost_line', p_cost_line, 'item_class', p_item_class));
    return admin_refusal_policy();
  end if;

  if not exists (select 1 from refusal_payers where code = p_payer) then
    raise exception using errcode = 'P0001', message = 'refusal_policy:unknown_payer';
  end if;

  insert into refusal_payer_rules
    (reason_code, cost_line, item_class, payer, note, updated_by)
  values
    (v_reason, p_cost_line, coalesce(p_item_class, 'any'), p_payer,
     nullif(btrim(coalesce(p_note, '')), ''), v_uid)
  on conflict (reason_code, cost_line, item_class) do update
    set payer = excluded.payer, note = excluded.note, updated_by = excluded.updated_by
  returning id into v_id;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_set_refusal_payer', 'refusal_payer_rules', v_id::text,
          jsonb_build_object('reason', v_reason, 'cost_line', p_cost_line,
                             'item_class', p_item_class, 'payer', p_payer,
                             'note', nullif(btrim(coalesce(p_note, '')), '')));
  return admin_refusal_policy();
end $$;

comment on function admin_set_refusal_payer(text, text, text, text, text) is
  'Write one exception to the item rule, or clear it with a null payer. Returns the whole policy so the screen redraws from the server.';

create or replace function admin_waive_customer(
  p_customer uuid,
  p_amount bigint,
  p_note text default null
) returns bigint
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_bal bigint;
begin
  if p_amount is null or p_amount <= 0 then
    raise exception using errcode = 'P0001', message = 'money:invalid_amount';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('customer:' || p_customer::text, 0));
  select coalesce(sum(amount), 0) into v_bal
    from ledger_entries where account_type = 'customer' and account_id = p_customer;
  if p_amount > v_bal then
    raise exception using errcode = 'P0001', message = 'money:exceeds_balance';
  end if;
  insert into ledger_entries (account_type, account_id, entry_type, amount, note, created_by)
  values ('customer', p_customer, 'adjustment', -p_amount,
          coalesce(nullif(btrim(coalesce(p_note, '')), ''), 'refusal waiver'), v_uid);
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_waive_customer', 'ledger_entries', p_customer::text,
          jsonb_build_object('customer', p_customer, 'amount', p_amount,
                             'balance_before', v_bal,
                             'note', nullif(btrim(coalesce(p_note, '')), '')));
  return v_bal - p_amount;
end $$;

comment on function admin_waive_customer(uuid, bigint, text) is
  'Waive part or all of a customer''s balance as one append-only adjustment, capped at what they owe. Without it the first charged refusal keeps place_order refusing them for ever (0035:96-100).';

-- The admin's door keeps its name and its audit action, and takes a code now.
drop function if exists admin_record_refusal(uuid, text);

create or replace function admin_record_refusal(
  p_part_id uuid,
  p_reason_code text,
  p_note text default null
) returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v jsonb;
begin
  perform admin_orders_guard();
  v := order_part_outcome(p_part_id, 'refused', p_reason_code, p_note);
  return (v ->> 'outcome_id')::uuid;
end $$;

revoke execute on function admin_refusals_list(date, date, int, timestamptz) from public, anon;
revoke execute on function admin_refusal_policy() from public, anon;
revoke execute on function admin_set_refusal_payer(text, text, text, text, text) from public, anon;
revoke execute on function admin_waive_customer(uuid, bigint, text) from public, anon;
revoke execute on function admin_record_refusal(uuid, text, text) from public, anon;
grant execute on function admin_refusals_list(date, date, int, timestamptz) to authenticated;
grant execute on function admin_refusal_policy() to authenticated;
grant execute on function admin_set_refusal_payer(text, text, text, text, text) to authenticated;
grant execute on function admin_waive_customer(uuid, bigint, text) to authenticated;
grant execute on function admin_record_refusal(uuid, text, text) to authenticated;
