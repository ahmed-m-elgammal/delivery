-- 0208: the vendor actions an admin would have to answer for later.
--
-- Six admin functions write and never insert into audit_log: creating a vendor,
-- editing it, suspending or approving it, handing someone staff access, linking a
-- rider and clearing an account deletion. 0199 fixed the same gap for a
-- cancellation; these are the rest, and the two that matter most are here first -
-- suspending a vendor and handing out staff access are the two an admin would be
-- asked about afterwards, and today the trail shows nothing at all.
--
-- The action names follow the ones the screen already uses ('admin_cancel_order',
-- 'admin_assign_rider'): admin_<verb>_<noun>, one per function, so the audit
-- filter can offer them in the family the work belongs to.
--
-- admin_assign_vendor_staff_by_phone and _by_email both call
-- admin_assign_vendor_staff, so the row is written once, in the one place that
-- does the write, however the admin picked the login.
--
-- A refused call raises before the insert, so a rejected attempt writes nothing.

create or replace function admin_create_vendor(
  p_type_code text, p_slug text, p_name jsonb,
  p_delivery_mode text default 'platform_riders', p_branch_name text default 'main')
returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
  v_uid uuid := auth.uid();
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if p_slug is null or p_slug !~ '^[a-z0-9][a-z0-9-]{1,62}$' then
    raise exception 'vendor:bad_slug' using errcode = 'P0001';
  end if;
  if p_name is null or coalesce(p_name->>'ar', '') = '' or coalesce(p_name->>'en', '') = '' then
    raise exception 'vendor:name_needs_ar_and_en' using errcode = 'P0001';
  end if;
  if exists (select 1 from vendors where slug = p_slug) then
    raise exception 'vendor:slug_taken' using errcode = 'P0001';
  end if;
  insert into vendors (type_code, slug, name, status, delivery_mode)
    values (p_type_code, p_slug, p_name, 'draft', p_delivery_mode)
    returning id into v_id;
  insert into vendor_branches (vendor_id, name) values (v_id, coalesce(nullif(p_branch_name, ''), 'main'));
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_create_vendor', 'vendors', v_id::text,
          jsonb_build_object('slug', p_slug, 'type_code', p_type_code,
                             'delivery_mode', p_delivery_mode));
  return v_id;
end $$;

create or replace function admin_update_vendor(
  p_vendor_id uuid, p_name jsonb default null, p_delivery_mode text default null,
  p_supports_pickup boolean default null, p_commission_pct numeric default null)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_before vendors%rowtype;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if p_name is not null and (coalesce(p_name->>'ar', '') = '' or coalesce(p_name->>'en', '') = '') then
    raise exception 'vendor:name_needs_ar_and_en' using errcode = 'P0001';
  end if;
  if p_commission_pct is not null and (p_commission_pct < 0 or p_commission_pct > 100) then
    raise exception 'vendor:bad_commission' using errcode = 'P0001';
  end if;
  select * into v_before from vendors where id = p_vendor_id;
  if not found then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;
  update vendors set
    name = coalesce(p_name, name),
    delivery_mode = coalesce(p_delivery_mode, delivery_mode),
    supports_pickup = coalesce(p_supports_pickup, supports_pickup),
    commission_pct_override = coalesce(p_commission_pct, commission_pct_override)
  where id = p_vendor_id;
  -- what changed, not what was passed: a save that leaves a field alone is not a
  -- change to it
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_update_vendor', 'vendors', p_vendor_id::text,
          jsonb_strip_nulls(jsonb_build_object(
            'delivery_mode', case when p_delivery_mode is null or p_delivery_mode = v_before.delivery_mode
                                  then null else p_delivery_mode end,
            'supports_pickup', case when p_supports_pickup is null or p_supports_pickup = v_before.supports_pickup
                                    then null else p_supports_pickup end,
            'commission_pct', case when p_commission_pct is null
                                    or p_commission_pct = v_before.commission_pct_override
                                   then null else p_commission_pct end,
            'name_changed', case when p_name is null or p_name = v_before.name then null else true end)));
end $$;

create or replace function admin_set_vendor_status(p_vendor_id uuid, p_status text)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_old text;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if p_status not in ('draft', 'active', 'suspended') then
    raise exception 'vendor:bad_status' using errcode = 'P0001';
  end if;
  -- a vendor goes live only with a login that can run it and an open branch
  if p_status = 'active' and not (
       exists (select 1 from vendor_staff where vendor_id = p_vendor_id)
       and exists (select 1 from vendor_branches where vendor_id = p_vendor_id and is_active)) then
    raise exception 'vendor:needs_staff_and_branch' using errcode = 'P0001';
  end if;
  select status into v_old from vendors where id = p_vendor_id;
  if not found then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;
  update vendors set status = p_status where id = p_vendor_id;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_set_vendor_status', 'vendors', p_vendor_id::text,
          jsonb_build_object('old', v_old, 'new', p_status));
end $$;

create or replace function admin_assign_vendor_staff(
  p_vendor_id uuid, p_user_id uuid, p_staff_role text default 'owner')
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_old text;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if p_staff_role not in ('owner', 'staff') then
    raise exception 'vendor:bad_staff_role' using errcode = 'P0001';
  end if;
  if not exists (select 1 from vendors where id = p_vendor_id) then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;
  if not exists (select 1 from users where id = p_user_id) then
    raise exception 'vendor:user_not_found' using errcode = 'P0001';
  end if;
  select staff_role into v_old from vendor_staff
   where vendor_id = p_vendor_id and user_id = p_user_id;
  insert into vendor_staff (vendor_id, user_id, staff_role)
    values (p_vendor_id, p_user_id, p_staff_role)
    on conflict (vendor_id, user_id) do update set staff_role = excluded.staff_role;
  -- a role change on an existing login is the case worth reading back later
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_assign_vendor_staff', 'vendor_staff', p_vendor_id::text,
          jsonb_strip_nulls(jsonb_build_object(
            'user_id', p_user_id, 'role', p_staff_role,
            'old_role', case when v_old is null or v_old = p_staff_role then null else v_old end)));
end $$;

comment on function admin_set_vendor_status(uuid, text) is
  'Approve, suspend or park a vendor. Writes an audit_log row: suspending a vendor is the change an admin is asked about later (0208).';
