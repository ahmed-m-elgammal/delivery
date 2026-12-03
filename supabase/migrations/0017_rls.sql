-- 0017: Row Level Security on every table (task 0.10, schema-v1 section 12).
-- Money, status, totals and dispatch writes go only through server functions
-- (service role bypasses RLS), so clients get no insert/update/delete on
-- those tables at all. Policies are written for PUBLIC plus auth.uid()
-- checks so they also load on a plain local Postgres test database.

-- role helpers (security definer so policies do not recurse into user_roles)
create or replace function has_role(p_role text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from user_roles
    where user_id = auth.uid() and role = p_role and status = 'approved')
$$;

create or replace function is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select has_role('admin')
$$;

create or replace function is_vendor_member(p_vendor_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from vendor_staff
                 where user_id = auth.uid() and vendor_id = p_vendor_id)
$$;

create or replace function is_linked_rider_of(p_vendor_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from vendor_riders
                 where rider_id = auth.uid() and vendor_id = p_vendor_id)
$$;

alter table users enable row level security;
alter table user_roles enable row level security;
alter table addresses enable row level security;
alter table device_tokens enable row level security;
alter table user_blocks enable row level security;
alter table vendor_types enable row level security;
alter table vendors enable row level security;
alter table vendor_branches enable row level security;
alter table branch_hours enable row level security;
alter table branch_closures enable row level security;
alter table vendor_staff enable row level security;
alter table vendor_riders enable row level security;
alter table categories enable row level security;
alter table items enable row level security;
alter table item_variants enable row level security;
alter table weight_options enable row level security;
alter table option_groups enable row level security;
alter table item_option_groups enable row level security;
alter table options enable row level security;
alter table option_variant_prices enable row level security;
alter table item_edits enable row level security;
alter table status_flows enable row level security;
alter table status_steps enable row level security;
alter table order_events enable row level security;
alter table orders enable row level security;
alter table order_parts enable row level security;
alter table order_items enable row level security;
alter table order_item_price_events enable row level security;
alter table refusals enable row level security;
alter table riders enable row level security;
alter table rider_locations enable row level security;
alter table shifts enable row level security;
alter table dispatch_offers enable row level security;
alter table alerts enable row level security;
alter table ledger_entries enable row level security;
alter table settlements enable row level security;
alter table promos enable row level security;
alter table promo_uses enable row level security;
alter table settings enable row level security;
alter table vendor_settings enable row level security;
alter table settings_history enable row level security;
alter table notifications enable row level security;
alter table audit_log enable row level security;

-- people
create policy users_self on users for select using (id = auth.uid() or is_admin());
create policy users_self_update on users for update using (id = auth.uid());
create policy user_roles_read on user_roles for select using (user_id = auth.uid() or is_admin());
create policy addresses_owner on addresses for all using (user_id = auth.uid());
create policy device_tokens_owner on device_tokens for all using (user_id = auth.uid());
create policy user_blocks_read on user_blocks for select using (user_id = auth.uid() or is_admin());

-- catalog: publicly readable (guests browse); writes only through server functions
create policy vendor_types_read on vendor_types for select using (true);
create policy vendors_read on vendors for select using (status = 'active' or is_admin() or is_vendor_member(id));
create policy branches_read on vendor_branches for select using (true);
create policy branch_hours_read on branch_hours for select using (true);
create policy branch_closures_read on branch_closures for select using (true);
create policy vendor_staff_read on vendor_staff for select using (user_id = auth.uid() or is_admin());
create policy vendor_riders_read on vendor_riders for select using (rider_id = auth.uid() or is_admin());
create policy categories_read on categories for select using (true);
create policy items_read on items for select using (true);
create policy item_variants_read on item_variants for select using (true);
create policy weight_options_read on weight_options for select using (true);
create policy option_groups_read on option_groups for select using (true);
create policy item_option_groups_read on item_option_groups for select using (true);
create policy options_read on options for select using (true);
create policy option_variant_prices_read on option_variant_prices for select using (true);
create policy item_edits_vendor on item_edits for select using (is_vendor_member(vendor_id) or is_admin());

-- status config is readable so apps render the steps; events are read with the order
create policy status_flows_read on status_flows for select using (true);
create policy status_steps_read on status_steps for select using (true);
create policy order_events_read on order_events for select using (
  exists (select 1 from orders o where o.id = order_events.order_id
          and (o.customer_id = auth.uid() or is_admin()))
  or exists (select 1 from order_parts p where p.id = order_events.part_id
             and (p.rider_id = auth.uid() or is_vendor_member(p.vendor_id))));

-- orders: customer sees own; rider sees parts assigned to them; vendor staff see own vendor
create policy orders_customer on orders for select using (customer_id = auth.uid() or is_admin());
create policy order_parts_read on order_parts for select using (
  rider_id = auth.uid()
  or is_vendor_member(vendor_id)
  or exists (select 1 from orders o where o.id = order_parts.order_id and o.customer_id = auth.uid())
  or is_admin());
create policy order_items_read on order_items for select using (
  exists (select 1 from order_parts p where p.id = order_items.part_id
          and (p.rider_id = auth.uid() or is_vendor_member(p.vendor_id)
               or exists (select 1 from orders o where o.id = p.order_id and o.customer_id = auth.uid())))
  or is_admin());
create policy order_item_price_events_read on order_item_price_events for select using (
  exists (select 1 from order_items i join order_parts p on p.id = i.part_id
          where i.id = order_item_price_events.order_item_id
          and (p.rider_id = auth.uid() or is_vendor_member(p.vendor_id)))
  or is_admin());
create policy refusals_read on refusals for select using (customer_id = auth.uid() or is_admin());

-- riders
create policy riders_self on riders for select using (user_id = auth.uid() or is_admin());
create policy rider_locations_self on rider_locations for all using (rider_id = auth.uid());
create policy shifts_self on shifts for all using (rider_id = auth.uid());
create policy dispatch_offers_self on dispatch_offers for select using (rider_id = auth.uid() or is_admin());
create policy alerts_admin on alerts for select using (is_admin());

-- money: each account reads only its own rows; writes only via server functions
create policy ledger_own on ledger_entries for select using (
  (account_type in ('rider', 'customer') and account_id = auth.uid())
  or (account_type = 'vendor' and is_vendor_member(account_id))
  or is_admin());
create policy settlements_read on settlements for select using (
  (account_type in ('rider', 'customer') and account_id = auth.uid())
  or (account_type = 'vendor' and is_vendor_member(account_id))
  or is_admin());

-- promos: active promos are readable; uses are own rows
create policy promos_read on promos for select using (status = 'active' or is_vendor_member(vendor_id) or is_admin());
create policy promo_uses_own on promo_uses for select using (user_id = auth.uid() or is_admin());

-- settings: readable by signed-in users; history is admin only
create policy settings_read on settings for select using (auth.uid() is not null or is_admin());
create policy vendor_settings_read on vendor_settings for select using (is_vendor_member(vendor_id) or is_admin());
create policy settings_history_admin on settings_history for select using (is_admin());

-- notifications: own rows only
create policy notifications_own on notifications for select using (user_id = auth.uid());
create policy notifications_read_own on notifications for update using (user_id = auth.uid());
create policy audit_log_admin on audit_log for select using (is_admin());
