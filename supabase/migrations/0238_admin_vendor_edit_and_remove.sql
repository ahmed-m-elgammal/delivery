-- 0238: an admin can correct a shop's name, type and delivery mode, and can
-- remove a shop that never took an order.
--
-- The gap this closes, seen on the production console: a shop's type is fixed
-- the moment it is created, and a shop cannot be removed at all. The dashboard
-- offers Activate and Suspend and nothing else, so a wrong tap on the type at
-- creation is permanent and a shop added by mistake stays in the list forever.
-- Ali has fourteen shops to add and one of them is already wrong.
--
-- Two functions, admin only in the same way as 0055: anyone else gets 42501.
--
--   admin_edit_vendor(p_vendor_id, p_name, p_type_code, p_delivery_mode)
--     The console's edit screen, and nothing more than that screen: the two
--     names, the type and the delivery mode. The slug is not a parameter, so an
--     edit cannot change the address a shop is known by, and the login, the
--     menu, the branches and the orders are not touched by this function at all.
--     It is separate from admin_update_vendor (0209) rather than an extra
--     argument on it, because that function also writes supports_pickup and
--     commission_pct_override and the edit screen must not: a narrower signature
--     is what makes "nothing else changes" true rather than a promise.
--     Type and delivery may change on a live shop: a wrong tap has to be
--     fixable, and neither value is read by an order that already exists.
--
--   admin_remove_vendor(p_vendor_id)
--     Refuses when the shop has any order (order_parts, or an order line that
--     points at one of its items), any promo code, or any linked rider, and
--     answers with a code the screen words. Otherwise it deletes the shop, which
--     takes its branches (with their hours and closures), its categories, its
--     items (with variants, options and pending edits), its settings, its
--     branch-hours and its staff links with it, through the cascades 0003 and
--     0004 already declare.
--
-- Why the refusals are refusals and not cascades. Order history is the record
-- the business keeps: order_parts.vendor_id (0006) and order_items.item_id
-- (0006) both refuse a delete, so a shop with an order cannot be removed even
-- by accident, and this function says which sentence to show instead of letting
-- a foreign key surface as a server error. A promo code is money that was
-- promised - promo_uses rows are what a customer was charged against - and
-- riders.vendor_id is another person's setup; both refuse a delete in the schema
-- as well. Each of those three has its own code, and the console offers Suspend
-- in their place.
--
-- The logins. The function answers with the user ids of the shop's staff whose
-- only shop this was. Removing a login is an admin API call and cannot happen in
-- SQL (0174), so the edge function remove-vendor takes that list, re-checks on
-- the service key that each one still owns no shop and carries an internal
-- address, and only then deletes it. A login that also owns another shop is not
-- in the list, and the function leaves it alone.
--
-- The audit rows. Both functions write one, in the shape 0209 established, and
-- an edit that changes nothing writes nothing at all (0211's rule): a save with
-- the same values is not a change to answer for later.
--
-- Errors are P0001 with 'vendor:<code>' so the dashboard maps the code to a
-- localized sentence and never shows server text:
--   bad_type, bad_delivery_mode, name_needs_ar_and_en, not_found, has_orders,
--   has_promos, has_riders

create or replace function admin_edit_vendor(
  p_vendor_id uuid,
  p_name jsonb,
  p_type_code text,
  p_delivery_mode text
) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_before vendors%rowtype;
  v_name jsonb;
  v_diff jsonb;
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
  -- shop write one after the other and the audit row says what each one changed
  select * into v_before from vendors where id = p_vendor_id for update;
  if not found then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;

  -- checked only when the type is being changed: a shop whose type was retired
  -- in vendor_types can still have its name corrected
  if p_type_code is distinct from v_before.type_code
     and not exists (select 1 from vendor_types t
                      where t.code = p_type_code and t.is_active) then
    raise exception 'vendor:bad_type' using errcode = 'P0001';
  end if;

  v_name := jsonb_build_object(
    'ar', btrim(p_name ->> 'ar'),
    'en', btrim(p_name ->> 'en'));

  v_diff := jsonb_strip_nulls(jsonb_build_object(
    'type_code', case when p_type_code is distinct from v_before.type_code
                      then p_type_code end,
    'old_type_code', case when p_type_code is distinct from v_before.type_code
                          then v_before.type_code end,
    'delivery_mode', case when p_delivery_mode is distinct from v_before.delivery_mode
                          then p_delivery_mode end,
    'old_delivery_mode', case when p_delivery_mode is distinct from v_before.delivery_mode
                              then v_before.delivery_mode end,
    'name_changed', case when v_name is distinct from v_before.name then true end));

  update vendors set
    name = v_name,
    type_code = p_type_code,
    delivery_mode = p_delivery_mode
  where id = p_vendor_id;

  -- a save that changed nothing is not a change to answer for later
  if v_diff <> '{}'::jsonb then
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'admin_edit_vendor', 'vendors', p_vendor_id::text, v_diff);
  end if;
end $$;

comment on function admin_edit_vendor(uuid, jsonb, text, text) is
  'The console edit screen: the two names, the type and the delivery mode of a shop, live or not. The slug, the login, the menu and the orders are not reachable from here (0238).';

create or replace function admin_remove_vendor(p_vendor_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_row vendors%rowtype;
  v_branches int;
  v_items int;
  v_logins uuid[];
  v_emails text[];
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  -- locked so a second removal, or an order placed against this shop at the same
  -- moment, cannot interleave with the counts and the delete below
  select * into v_row from vendors where id = p_vendor_id for update;
  if not found then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;

  -- the three things a removal would damage, each refused by name. The order
  -- check also catches an order line that points at one of the shop's items,
  -- which is the same record seen from the other side.
  if exists (select 1 from order_parts p where p.vendor_id = p_vendor_id)
     or exists (select 1 from order_items oi
                  join items i on i.id = oi.item_id
                 where i.vendor_id = p_vendor_id) then
    raise exception 'vendor:has_orders' using errcode = 'P0001';
  end if;
  if exists (select 1 from promos pr where pr.vendor_id = p_vendor_id) then
    raise exception 'vendor:has_promos' using errcode = 'P0001';
  end if;
  if exists (select 1 from riders r where r.vendor_id = p_vendor_id) then
    raise exception 'vendor:has_riders' using errcode = 'P0001';
  end if;

  select count(*) into v_branches from vendor_branches b where b.vendor_id = p_vendor_id;
  select count(*) into v_items from items i where i.vendor_id = p_vendor_id;

  -- the logins this shop is the only home of. A login that also runs another
  -- shop stays, and the caller is told nothing about it: it is not this shop's
  -- to remove.
  select coalesce(array_agg(distinct s.user_id), '{}'::uuid[]) into v_logins
    from vendor_staff s
   where s.vendor_id = p_vendor_id
     and not exists (select 1 from vendor_staff o
                      where o.user_id = s.user_id and o.vendor_id <> p_vendor_id);
  select coalesce(array_agg(u.email order by u.email), '{}'::text[]) into v_emails
    from users u
   where u.id = any (v_logins) and coalesce(u.email, '') <> '';

  delete from vendors where id = p_vendor_id;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_remove_vendor', 'vendors', p_vendor_id::text,
          jsonb_build_object(
            'slug', v_row.slug,
            'type_code', v_row.type_code,
            'delivery_mode', v_row.delivery_mode,
            'branches', v_branches,
            'items', v_items,
            'logins', coalesce(array_length(v_logins, 1), 0)));

  return jsonb_build_object(
    'removed', true,
    'slug', v_row.slug,
    'name', v_row.name,
    'branches', v_branches,
    'items', v_items,
    'login_user_ids', to_jsonb(v_logins),
    'login_emails', to_jsonb(v_emails));
end $$;

comment on function admin_remove_vendor(uuid) is
  'Removes a shop that has no order, no promo code and no linked rider, with its branches, menu, settings and staff links. Answers with the logins it leaves orphaned so the edge function remove-vendor can delete them (0238).';

revoke execute on function admin_edit_vendor(uuid, jsonb, text, text) from public, anon;
revoke execute on function admin_remove_vendor(uuid) from public, anon;
grant execute on function admin_edit_vendor(uuid, jsonb, text, text) to authenticated;
grant execute on function admin_remove_vendor(uuid) to authenticated;
