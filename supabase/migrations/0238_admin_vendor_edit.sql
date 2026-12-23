-- 0238: an admin can correct a shop's name, type and delivery mode.
--
-- The gap this closes, seen on the production console: a shop's type is fixed
-- the moment it is created, and the dashboard offers Activate and Suspend and
-- nothing else. A wrong tap on the type at creation is permanent, and Ali has
-- fourteen shops to add with one of them already wrong.
--
-- admin_edit_vendor is the console's edit screen and nothing more than that
-- screen: the two names, the type and the delivery mode. Admin only, in the same
-- way as 0055 - anyone else gets 42501.
--
-- What it cannot reach is the point of it. The slug is not a parameter, so an
-- edit cannot move the address a shop is known by. The login, the menu, the
-- branches and the orders are not parameters either: the update below writes
-- name, type_code and delivery_mode and nothing else, and vendors carries only
-- its updated_at trigger, so nothing downstream fires.
--
-- It is separate from admin_update_vendor (0209) rather than an extra argument
-- on it, because that function also writes supports_pickup and
-- commission_pct_override and the edit screen must not: a narrower signature is
-- what makes "nothing else changes" true rather than a promise.
--
-- Type and delivery may change on a live shop. A wrong tap has to be fixable
-- without taking the shop off the app first, and neither value is read by an
-- order that already exists: an order part carries its own delivery_mode,
-- commission and status (0006), so history does not move when the shop's
-- settings do.
--
-- The audit row says what each field was and what it became, including the two
-- names - an admin reading the trail a month later is asking what the shop used
-- to be called. A save that changes nothing writes no row (0211's rule): a save
-- with the same values is not a change to answer for later.
--
-- Errors are P0001 with 'vendor:<code>' so the dashboard maps the code to a
-- localized sentence and never shows server text:
--   bad_type, bad_delivery_mode, name_needs_ar_and_en, not_found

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

  v_diff := jsonb_strip_nulls(jsonb_build_object(
    'type_code', case when p_type_code is distinct from v_before.type_code
                      then p_type_code end,
    'old_type_code', case when p_type_code is distinct from v_before.type_code
                          then v_before.type_code end,
    'delivery_mode', case when p_delivery_mode is distinct from v_before.delivery_mode
                          then p_delivery_mode end,
    'old_delivery_mode', case when p_delivery_mode is distinct from v_before.delivery_mode
                              then v_before.delivery_mode end,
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
    delivery_mode = p_delivery_mode
  where id = p_vendor_id;

  if v_diff <> '{}'::jsonb then
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'admin_edit_vendor', 'vendors', p_vendor_id::text, v_diff);
  end if;
end $$;

comment on function admin_edit_vendor(uuid, jsonb, text, text) is
  'The console edit screen: the two names, the type and the delivery mode of a shop, live or not. The slug, the login, the menu, the branches and the orders are not reachable from here (0238).';

revoke execute on function admin_edit_vendor(uuid, jsonb, text, text) from public, anon;
grant execute on function admin_edit_vendor(uuid, jsonb, text, text) to authenticated;
