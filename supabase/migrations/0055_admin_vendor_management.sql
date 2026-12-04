-- 0055: admin vendor management. An admin creates a vendor (draft, with one
-- branch), edits it, assigns its login, and approves or suspends it. All
-- admin only: anyone else gets 42501. Vendors stay read-only for clients; the
-- only write path is these functions.

create or replace function admin_create_vendor(
  p_type_code text, p_slug text, p_name jsonb,
  p_delivery_mode text default 'platform_riders', p_branch_name text default 'main')
returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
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
  return v_id;
end $$;

create or replace function admin_update_vendor(
  p_vendor_id uuid, p_name jsonb default null, p_delivery_mode text default null,
  p_supports_pickup boolean default null, p_commission_pct numeric default null)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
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
  update vendors set
    name = coalesce(p_name, name),
    delivery_mode = coalesce(p_delivery_mode, delivery_mode),
    supports_pickup = coalesce(p_supports_pickup, supports_pickup),
    commission_pct_override = coalesce(p_commission_pct, commission_pct_override)
  where id = p_vendor_id;
  if not found then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;
end $$;

create or replace function admin_set_vendor_status(p_vendor_id uuid, p_status text)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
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
  update vendors set status = p_status where id = p_vendor_id;
  if not found then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;
end $$;

create or replace function admin_assign_vendor_staff(
  p_vendor_id uuid, p_user_id uuid, p_staff_role text default 'owner')
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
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
  insert into vendor_staff (vendor_id, user_id, staff_role)
    values (p_vendor_id, p_user_id, p_staff_role)
    on conflict (vendor_id, user_id) do update set staff_role = excluded.staff_role;
end $$;

-- the admin picks the login by the phone it signed up with
create or replace function admin_assign_vendor_staff_by_phone(
  p_vendor_id uuid, p_phone text, p_staff_role text default 'owner')
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_user uuid;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  select id into v_user from users where phone = p_phone;
  if v_user is null then
    raise exception 'vendor:user_not_found' using errcode = 'P0001';
  end if;
  perform admin_assign_vendor_staff(p_vendor_id, v_user, p_staff_role);
end $$;

create or replace function admin_vendors_list()
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', v.id, 'slug', v.slug, 'type_code', v.type_code, 'name', v.name,
      'status', v.status, 'delivery_mode', v.delivery_mode,
      'supports_pickup', v.supports_pickup, 'is_busy', v.is_busy,
      'orders_today', (select count(*) from order_parts op where op.vendor_id = v.id
        and op.created_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')),
      'commission_pct_override', v.commission_pct_override,
      'branch_count', (select count(*) from vendor_branches b where b.vendor_id = v.id),
      'staff_count', (select count(*) from vendor_staff s where s.vendor_id = v.id),
      'pending_edits', (select count(*) from item_edits e where e.vendor_id = v.id and e.status = 'pending'),
      'created_at', v.created_at) order by v.created_at desc)
    from vendors v), '[]'::jsonb);
end $$;

revoke execute on function admin_create_vendor(text, text, jsonb, text, text) from public, anon;
revoke execute on function admin_update_vendor(uuid, jsonb, text, boolean, numeric) from public, anon;
revoke execute on function admin_set_vendor_status(uuid, text) from public, anon;
revoke execute on function admin_assign_vendor_staff(uuid, uuid, text) from public, anon;
revoke execute on function admin_assign_vendor_staff_by_phone(uuid, text, text) from public, anon;
grant execute on function admin_assign_vendor_staff_by_phone(uuid, text, text) to authenticated;
revoke execute on function admin_vendors_list() from public, anon;
grant execute on function admin_create_vendor(text, text, jsonb, text, text) to authenticated;
grant execute on function admin_update_vendor(uuid, jsonb, text, boolean, numeric) to authenticated;
grant execute on function admin_set_vendor_status(uuid, text) to authenticated;
grant execute on function admin_assign_vendor_staff(uuid, uuid, text) to authenticated;
grant execute on function admin_vendors_list() to authenticated;
