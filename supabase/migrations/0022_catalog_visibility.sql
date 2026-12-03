-- 0022: catalog visibility (review item 4). Draft and suspended vendors'
-- catalogs and soft-deleted items were readable by anyone through
-- using(true) policies. Read policies now require an active parent vendor,
-- or vendor membership, or admin; items also require deleted_at is null.
-- Cross-table checks go through security-definer helpers so the policy
-- expressions are not themselves RLS-filtered (the Q27 lesson).

create or replace function catalog_vendor_visible(p_vendor_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from vendors v
     where v.id = p_vendor_id
       and (v.status = 'active' or is_vendor_member(v.id) or is_admin()))
$$;

create or replace function catalog_item_visible(p_item_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from items i
     where i.id = p_item_id and i.deleted_at is null
       and catalog_vendor_visible(i.vendor_id))
$$;

create or replace function catalog_group_visible(p_group_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from option_groups g
     where g.id = p_group_id and catalog_vendor_visible(g.vendor_id))
$$;

create or replace function catalog_option_visible(p_option_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from options o
     where o.id = p_option_id and catalog_group_visible(o.group_id))
$$;

create or replace function catalog_variant_visible(p_variant_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from item_variants iv
     where iv.id = p_variant_id and catalog_item_visible(iv.item_id))
$$;

drop policy categories_read on categories;
drop policy items_read on items;
drop policy item_variants_read on item_variants;
drop policy weight_options_read on weight_options;
drop policy option_groups_read on option_groups;
drop policy item_option_groups_read on item_option_groups;
drop policy options_read on options;
drop policy option_variant_prices_read on option_variant_prices;

create policy categories_read on categories for select
  using (catalog_vendor_visible(vendor_id));
create policy items_read on items for select
  using (deleted_at is null and catalog_vendor_visible(vendor_id));
create policy item_variants_read on item_variants for select
  using (catalog_item_visible(item_id));
create policy weight_options_read on weight_options for select
  using (catalog_item_visible(item_id));
create policy option_groups_read on option_groups for select
  using (catalog_vendor_visible(vendor_id));
create policy item_option_groups_read on item_option_groups for select
  using (catalog_item_visible(item_id) or catalog_group_visible(group_id));
create policy options_read on options for select
  using (catalog_group_visible(group_id));
create policy option_variant_prices_read on option_variant_prices for select
  using (catalog_option_visible(option_id) or catalog_variant_visible(variant_id));
