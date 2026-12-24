-- 0316: the console sets the auto-confirm flag and the vendor list shows it.
--
-- 0315 adds vendors.auto_confirm and the behaviour behind it. This file is the
-- only surface an admin touches it through, in the two places the console
-- already reads and writes a shop:
--
--   admin_edit_vendor  the edit screen, with the flag as its fifth argument.
--                      null means "leave it as it is", so a caller that does not
--                      know the field - an older dashboard build, a test written
--                      before this - can never clear it by not mentioning it.
--                      The audit row says what it was and what it became, like
--                      every other field this function writes.
--
--   admin_vendors_list the list, which answers auto_confirm per shop so the row
--                      can say which shops confirm their own orders. Ali asked
--                      for that: nobody should have to wonder why an order
--                      confirmed itself.
--
-- The four-argument admin_edit_vendor is dropped, not kept beside the new one: a
-- default on the fifth argument would leave two functions answering the same
-- four-argument call, which PostgREST refuses as ambiguous. Dropping it and
-- creating the five-argument one with a default keeps every existing four-argument
-- call working (0238's test included).

drop function if exists admin_edit_vendor(uuid, jsonb, text, text);

create or replace function admin_edit_vendor(
  p_vendor_id uuid,
  p_name jsonb,
  p_type_code text,
  p_delivery_mode text,
  p_auto_confirm boolean default null
) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_before vendors%rowtype;
  v_name jsonb;
  v_diff jsonb;
  v_auto boolean;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if p_name is null
     or coalesce(btrim(p_name ->> 'ar'), '') = ''
     or coalesce(btrim(p_name ->> 'en'), '') = '' then
    raise exception 'vendor:name_needs_ar_and_en' using errcode = 'P0001';
  end if;
  if p_delivery_mode is null
     or p_delivery_mode not in ('platform_riders', 'own_riders') then
    raise exception 'vendor:bad_delivery_mode' using errcode = 'P0001';
  end if;

  -- the row is locked for the length of the call so two admins editing the same
  -- shop write one after the other and each audit row says what that admin changed
  select * into v_before from vendors where id = p_vendor_id for update;
  if not found then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;

  -- checked only when the type is being changed, against the table the picker is
  -- read from: a type retired in vendor_types leaves a shop that carries it
  -- editable, and a type added there is a valid choice with no code change here
  if p_type_code is distinct from v_before.type_code
     and not exists (select 1 from vendor_types t
                      where t.code = p_type_code and t.is_active) then
    raise exception 'vendor:bad_type' using errcode = 'P0001';
  end if;

  v_name := jsonb_build_object(
    'ar', btrim(p_name ->> 'ar'),
    'en', btrim(p_name ->> 'en'));
  -- the flag is written only when the caller named it (0316)
  v_auto := coalesce(p_auto_confirm, v_before.auto_confirm);

  v_diff := jsonb_strip_nulls(jsonb_build_object(
    'type_code', case when p_type_code is distinct from v_before.type_code
                      then p_type_code end,
    'old_type_code', case when p_type_code is distinct from v_before.type_code
                          then v_before.type_code end,
    'delivery_mode', case when p_delivery_mode is distinct from v_before.delivery_mode
                          then p_delivery_mode end,
    'old_delivery_mode', case when p_delivery_mode is distinct from v_before.delivery_mode
                              then v_before.delivery_mode end,
    'auto_confirm', case when p_auto_confirm is not null
                          and p_auto_confirm is distinct from v_before.auto_confirm
                         then p_auto_confirm end,
    'old_auto_confirm', case when p_auto_confirm is not null
                              and p_auto_confirm is distinct from v_before.auto_confirm
                             then v_before.auto_confirm end,
    'name_ar', case when v_name ->> 'ar' is distinct from v_before.name ->> 'ar'
                    then v_name ->> 'ar' end,
    'old_name_ar', case when v_name ->> 'ar' is distinct from v_before.name ->> 'ar'
                        then v_before.name ->> 'ar' end,
    'name_en', case when v_name ->> 'en' is distinct from v_before.name ->> 'en'
                    then v_name ->> 'en' end,
    'old_name_en', case when v_name ->> 'en' is distinct from v_before.name ->> 'en'
                        then v_before.name ->> 'en' end));

  update vendors set
    name = v_name,
    type_code = p_type_code,
    delivery_mode = p_delivery_mode,
    auto_confirm = v_auto
  where id = p_vendor_id;

  if v_diff <> '{}'::jsonb then
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'admin_edit_vendor', 'vendors', p_vendor_id::text, v_diff);
  end if;
end $$;

comment on function admin_edit_vendor(uuid, jsonb, text, text, boolean) is
  'The console edit screen: the two names, the type, the delivery mode and the auto-confirm flag of a shop, live or not. The slug, the login, the menu, the branches and the orders are not reachable from here (0238, 0316).';

revoke execute on function admin_edit_vendor(uuid, jsonb, text, text, boolean) from public, anon;
grant execute on function admin_edit_vendor(uuid, jsonb, text, text, boolean) to authenticated;

create or replace function admin_vendors_list()
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return coalesce((
    with today_orders as (
      -- one pass over today's orders, grouped by vendor, instead of a count
      -- subquery run once per vendor row. Cancelled orders are counted, but on
      -- their own line: Ali's decision, 8 Dec 2026, is that the total is the
      -- orders the vendor actually served today and a cancelled one is shown
      -- beside it rather than mixed in.
      select op.vendor_id,
             count(distinct o.id) filter (where not kpi_order_cancelled(o.id)) as n,
             count(distinct o.id) filter (where kpi_order_cancelled(o.id)) as cancelled_n
        from orders o join order_parts op on op.order_id = o.id
       where o.placed_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
       group by op.vendor_id)
    select jsonb_agg(jsonb_build_object(
      'id', v.id, 'slug', v.slug, 'type_code', v.type_code, 'name', v.name,
      'status', v.status, 'delivery_mode', v.delivery_mode,
      'supports_pickup', v.supports_pickup, 'is_busy', v.is_busy,
      -- 0316: the list says which shops confirm their own orders
      'auto_confirm', v.auto_confirm,
      'orders_today', coalesce(t.n, 0),
      'orders_today_cancelled', coalesce(t.cancelled_n, 0),
      'commission_pct_override', v.commission_pct_override,
      'branch_count', (select count(*) from vendor_branches b where b.vendor_id = v.id),
      'staff_count', (select count(*) from vendor_staff s where s.vendor_id = v.id),
      'pending_edits', (select count(*) from item_edits e where e.vendor_id = v.id and e.status = 'pending'),
      'created_at', v.created_at) order by v.created_at desc)
    from vendors v left join today_orders t on t.vendor_id = v.id), '[]'::jsonb);
end $$;
