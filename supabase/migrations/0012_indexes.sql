-- 0012: indexes (schema-v1 section 11)
create index vendors_type_status_idx on vendors (type_code, status);
create index vendor_branches_location_idx on vendor_branches using gist (location);
create index items_vendor_idx on items (vendor_id, category_id, is_available);
create index orders_customer_idx on orders (customer_id, placed_at desc);
create index orders_derived_status_idx on orders (derived_status);
create index orders_scheduled_idx on orders (scheduled_for) where scheduled_for is not null;
create index order_parts_vendor_idx on order_parts (vendor_id, status_code);
create index order_parts_rider_idx on order_parts (rider_id, status_code);
create index order_parts_release_idx on order_parts (release_at) where status_code = 'placed';
create index order_events_order_idx on order_events (order_id, at);
create index dispatch_offers_part_idx on dispatch_offers (part_id, answer);
create index dispatch_offers_rider_idx on dispatch_offers (rider_id, answer);
create index ledger_entries_account_idx on ledger_entries (account_type, account_id, created_at);
create index alerts_due_idx on alerts (due_at) where fired_at is null;
create index promo_uses_user_idx on promo_uses (promo_id, user_id);
create index notifications_user_idx on notifications (user_id, created_at desc);
create index refusals_customer_idx on refusals (customer_id, at);
