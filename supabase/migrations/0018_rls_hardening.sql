-- 0018: RLS hardening (review round 1, task 0.10)

-- 1. Account-control fields are server-managed: a signed-in user can edit
-- their profile but never is_flagged, is_blocked, refusal_count,
-- profile_complete or auth_provider. The service role (auth.uid() is null)
-- and admins can.
create or replace function protect_user_account_fields() returns trigger
language plpgsql as $$
begin
  if auth.uid() is not null and not is_admin() then
    if new.is_flagged is distinct from old.is_flagged
       or new.is_blocked is distinct from old.is_blocked
       or new.refusal_count is distinct from old.refusal_count
       or new.profile_complete is distinct from old.profile_complete
       or new.auth_provider is distinct from old.auth_provider then
      raise exception 'account-control fields are server-managed';
    end if;
  end if;
  return new;
end;
$$;
create trigger users_protect_account before update on users
  for each row execute function protect_user_account_fields();

-- 2. Q27: a flagged customer's order stays hidden from the vendor until Ali
-- approves it (call_confirmed_at set), so the vendor never cooks at risk.
-- security definer so the hold check itself is not filtered by orders RLS
create or replace function order_is_held(p_order_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from orders
                 where id = p_order_id and needs_confirmation_call
                   and call_confirmed_at is null)
$$;

drop policy order_parts_read on order_parts;
create policy order_parts_read on order_parts for select using (
  rider_id = auth.uid()
  or (is_vendor_member(vendor_id) and not order_is_held(order_id))
  or exists (select 1 from orders o where o.id = order_parts.order_id
             and o.customer_id = auth.uid())
  or is_admin());

-- 3. Promo codes are not enumerable: only the owning vendor staff and admins
-- read the table. Customers go through price_promo, which validates one code.
drop policy promos_read on promos;
create policy promos_read on promos for select using (
  is_vendor_member(vendor_id) or is_admin());
alter function price_promo(text, uuid, jsonb, bigint, bigint, timestamptz)
  security definer set search_path = public;

-- 4. Settings expose only the customer-facing keys; fee internals, commission
-- and refusal rules stay server-side.
create or replace function public_settings_keys() returns text[]
language sql immutable as $$
  select array[
    'help_whatsapp_number', 'cancel_window_min', 'unavailable_item_cancel_min',
    'scheduled_min_lead_min', 'scheduled_free_cancel_before_min',
    'pickup_hold_min', 'multi_vendor_cart_enabled', 'max_vendors_per_cart',
    'pickup_multi_vendor_enabled']
$$;
drop policy settings_read on settings;
create policy settings_read on settings for select using (
  key = any (public_settings_keys()) or is_admin());

-- 5. Catalog reads are limited to active vendors (draft and suspended vendors
-- are invisible). Live items are approved content by design: edits go through
-- item_edits and go live only after admin approval [AGREED].
drop policy items_read on items;
create policy items_read on items for select using (
  exists (select 1 from vendors v
          where v.id = items.vendor_id and v.status = 'active')
  or is_vendor_member(vendor_id) or is_admin());
drop policy categories_read on categories;
create policy categories_read on categories for select using (
  exists (select 1 from vendors v
          where v.id = categories.vendor_id and v.status = 'active')
  or is_vendor_member(vendor_id) or is_admin());
drop policy item_variants_read on item_variants;
create policy item_variants_read on item_variants for select using (
  exists (select 1 from items i join vendors v on v.id = i.vendor_id
          where i.id = item_variants.item_id and v.status = 'active')
  or is_admin());
drop policy weight_options_read on weight_options;
create policy weight_options_read on weight_options for select using (
  exists (select 1 from items i join vendors v on v.id = i.vendor_id
          where i.id = weight_options.item_id and v.status = 'active')
  or is_admin());
drop policy option_groups_read on option_groups;
create policy option_groups_read on option_groups for select using (
  exists (select 1 from vendors v
          where v.id = option_groups.vendor_id and v.status = 'active')
  or is_vendor_member(vendor_id) or is_admin());
drop policy item_option_groups_read on item_option_groups;
create policy item_option_groups_read on item_option_groups for select using (
  exists (select 1 from items i join vendors v on v.id = i.vendor_id
          where i.id = item_option_groups.item_id and v.status = 'active')
  or is_admin());
drop policy options_read on options;
create policy options_read on options for select using (
  exists (select 1 from option_groups g join vendors v on v.id = g.vendor_id
          where g.id = options.group_id and v.status = 'active')
  or is_admin());
drop policy option_variant_prices_read on option_variant_prices;
create policy option_variant_prices_read on option_variant_prices for select using (
  exists (select 1 from options o join option_groups g on g.id = o.group_id
          join vendors v on v.id = g.vendor_id
          where o.id = option_variant_prices.option_id and v.status = 'active')
  or is_admin());

-- 6. Vendors see their own linked riders (Q18).
drop policy vendor_riders_read on vendor_riders;
create policy vendor_riders_read on vendor_riders for select using (
  rider_id = auth.uid() or is_vendor_member(vendor_id) or is_admin());
