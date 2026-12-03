-- 0023: hot-path indexes and policy performance (review items 7, 8, 9).
-- Every listed foreign key and lookup column gets a btree index so no hot
-- path scans. auth.uid() is wrapped as (select auth.uid()) in every policy
-- and helper so it evaluates once per query, and shifts/rider_locations
-- require the rider role; admins keep read access for the live board (Q50).

create index order_parts_order_idx on order_parts (order_id);
create index order_items_part_idx on order_items (part_id);
create index order_events_part_idx on order_events (part_id);
create index ledger_entries_order_idx on ledger_entries (order_id);
-- plain part_id index: the partial unique indexes only serve queries that
-- also filter entry_type; the ledger-by-part lookup does not (review round 5)
create index ledger_entries_part_idx on ledger_entries (part_id);
create index addresses_user_idx on addresses (user_id);
create index device_tokens_user_idx on device_tokens (user_id);
create index shifts_rider_idx on shifts (rider_id);
create index vendor_staff_user_idx on vendor_staff (user_id);
create index vendor_riders_rider_idx on vendor_riders (rider_id);
create index item_variants_item_idx on item_variants (item_id);
create index weight_options_item_idx on weight_options (item_id);
create index options_group_idx on options (group_id);
create index categories_vendor_idx on categories (vendor_id);
create index vendor_branches_vendor_idx on vendor_branches (vendor_id);
create index order_item_price_events_item_idx on order_item_price_events (order_item_id);
create index refusals_part_idx on refusals (part_id);
create index item_edits_vendor_idx on item_edits (vendor_id);
create index branch_closures_branch_idx on branch_closures (branch_id);
create index alerts_part_idx on alerts (part_id);
create index orders_promo_idx on orders (promo_id) where promo_id is not null;
create index item_option_groups_group_idx on item_option_groups (group_id);
create index option_variant_prices_variant_idx on option_variant_prices (variant_id);

-- helpers: one auth.uid() evaluation per query
create or replace function has_role(p_role text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from user_roles
    where user_id = (select auth.uid()) and role = p_role and status = 'approved')
$$;

create or replace function is_vendor_member(p_vendor_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from vendor_staff
                 where user_id = (select auth.uid()) and vendor_id = p_vendor_id)
$$;

create or replace function is_linked_rider_of(p_vendor_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from vendor_riders
                 where rider_id = (select auth.uid()) and vendor_id = p_vendor_id)
$$;

-- users and account tables
drop policy users_self on users;
create policy users_self on users for select using (id = (select auth.uid()) or is_admin());
drop policy users_self_update on users;
create policy users_self_update on users for update using (id = (select auth.uid()));
drop policy user_roles_read on user_roles;
create policy user_roles_read on user_roles for select using (user_id = (select auth.uid()) or is_admin());
drop policy addresses_owner on addresses;
create policy addresses_owner on addresses for all using (user_id = (select auth.uid()));
drop policy device_tokens_owner on device_tokens;
create policy device_tokens_owner on device_tokens for all using (user_id = (select auth.uid()));
drop policy user_blocks_read on user_blocks;
create policy user_blocks_read on user_blocks for select using (user_id = (select auth.uid()) or is_admin());
drop policy vendor_staff_read on vendor_staff;
create policy vendor_staff_read on vendor_staff for select using (user_id = (select auth.uid()) or is_admin());
drop policy vendor_riders_read on vendor_riders;
create policy vendor_riders_read on vendor_riders for select using (
  rider_id = (select auth.uid()) or is_vendor_member(vendor_id) or is_admin());

-- orders and events (0019 held-order guards preserved)
drop policy orders_customer on orders;
create policy orders_customer on orders for select using (customer_id = (select auth.uid()) or is_admin());
drop policy order_parts_read on order_parts;
create policy order_parts_read on order_parts for select using (
  rider_id = (select auth.uid())
  or (is_vendor_member(vendor_id) and not order_is_held(order_id))
  or exists (select 1 from orders o where o.id = order_parts.order_id
             and o.customer_id = (select auth.uid()))
  or is_admin());
drop policy order_items_read on order_items;
create policy order_items_read on order_items for select using (
  exists (select 1 from order_parts p where p.id = order_items.part_id
          and (p.rider_id = (select auth.uid())
               or (is_vendor_member(p.vendor_id) and not order_is_held(p.order_id))
               or exists (select 1 from orders o where o.id = p.order_id
                          and o.customer_id = (select auth.uid()))))
  or is_admin());
drop policy order_events_read on order_events;
create policy order_events_read on order_events for select using (
  exists (select 1 from orders o where o.id = order_events.order_id
          and (o.customer_id = (select auth.uid()) or is_admin()))
  or exists (select 1 from order_parts p where p.id = order_events.part_id
             and (p.rider_id = (select auth.uid())
                  or (is_vendor_member(p.vendor_id)
                      and not order_is_held(p.order_id)))));
drop policy order_item_price_events_read on order_item_price_events;
create policy order_item_price_events_read on order_item_price_events for select using (
  exists (select 1 from order_items i join order_parts p on p.id = i.part_id
          where i.id = order_item_price_events.order_item_id
          and (p.rider_id = (select auth.uid())
               or (is_vendor_member(p.vendor_id) and not order_is_held(p.order_id))))
  or is_admin());
drop policy refusals_read on refusals;
create policy refusals_read on refusals for select using (customer_id = (select auth.uid()) or is_admin());

-- riders: shifts and locations require the rider role (review item 9);
-- admins read them for the live board (Q50)
drop policy riders_self on riders;
create policy riders_self on riders for select using (user_id = (select auth.uid()) or is_admin());
drop policy rider_locations_self on rider_locations;
create policy rider_locations_self on rider_locations for all
  using (rider_id = (select auth.uid()) and has_role('rider'));
create policy rider_locations_admin_read on rider_locations for select using (is_admin());
drop policy shifts_self on shifts;
create policy shifts_self on shifts for all
  using (rider_id = (select auth.uid()) and has_role('rider'));
create policy shifts_admin_read on shifts for select using (is_admin());
drop policy dispatch_offers_self on dispatch_offers;
create policy dispatch_offers_self on dispatch_offers for select using (
  rider_id = (select auth.uid()) or is_admin());

-- money
drop policy ledger_own on ledger_entries;
create policy ledger_own on ledger_entries for select using (
  (account_type in ('rider', 'customer') and account_id = (select auth.uid()))
  or (account_type = 'vendor' and is_vendor_member(account_id))
  or is_admin());
drop policy settlements_read on settlements;
create policy settlements_read on settlements for select using (
  (account_type in ('rider', 'customer') and account_id = (select auth.uid()))
  or (account_type = 'vendor' and is_vendor_member(account_id))
  or is_admin());

-- promos and notifications
drop policy promo_uses_own on promo_uses;
create policy promo_uses_own on promo_uses for select using (user_id = (select auth.uid()) or is_admin());
drop policy notifications_own on notifications;
create policy notifications_own on notifications for select using (user_id = (select auth.uid()));
drop policy notifications_read_own on notifications;
create policy notifications_read_own on notifications for update using (user_id = (select auth.uid()));
