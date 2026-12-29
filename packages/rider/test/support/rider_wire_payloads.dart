/// The server's own answers, recorded rather than written by hand.
///
/// Every string below is what the function returned when it ran against a real
/// PostgreSQL 16 with every file in `supabase/migrations` applied, over a
/// fixture built the way `supabase/tests/0109_rider_claim_pool.sql` builds one:
/// one order, two vendors, two bags, both accepted and then marked ready by
/// their own kitchen, then claimed by one approved rider.
///
/// The order is 1000 + 5000 of food and a 3125 fee, so the pool card carries
/// 9125 of cash and the fee once, and each bag's card carries its own food and
/// the same order fee. A column rename, a changed unit or a new required field
/// on either side of the wire has to fail the tests that read these, because
/// nothing here is invented: it is the payload the app parses in the field.
///
/// The second addition, stated the same way: the order-level "note" that 0234
/// adds to rider_card_json was put into these bodies from that migration's own
/// expression (`nullif(btrim(o.note), '')`), not re-recorded, for the same
/// reason - this environment has no Postgres server. The function itself is
/// what CI's db job proves.
///
/// The one exception, stated plainly: the three order-level fields 0161 adds
/// (order_id, order_status, order_cash_piasters) were added here from the
/// migration's own formula, not re-recorded from a database, because this
/// environment has no Postgres server. order_cash_piasters is the two bags
/// (1000 + 5000) plus the order's 3125 fee - the same 9125 the pool card
/// carries before the claim - and order_status is the least advanced open bag,
/// ready in every payload below. CI's db job is what proves the function.
library;

/// `rider_pool()`: the two-vendor order as one claimable card.
const String riderPoolPayload = r'''{"online": true, "orders": [{"number": "MK-000008", "vendors": [{"distance_m": 6753, "branch_name": "Downtown", "branch_address": "5 Talaat Harb St", "vendor_name_ar": "مشويات النيل", "vendor_name_en": "Nile Grill"}, {"distance_m": 6925, "branch_name": "Zamalek", "branch_address": "12 26 July St", "vendor_name_ar": "بقالة النور", "vendor_name_en": "Noor Market"}], "order_id": "c0a13000-0000-4000-8000-000000000001", "ready_at": "2026-12-09T14:59:15.044844+02:00", "scheduled_for": null, "distance_m": 6753, "item_count": 11, "part_count": 2, "server_time": "2026-12-09T14:59:15.044844+02:00", "cash_piasters": 9125, "needs_preparation": true, "delivery_fee_piasters": 3125, "delivery_fee_collected": false}], "server_time": "2026-12-09T14:59:15.044844+02:00", "active_claims": 0, "max_active_claims": 1}''';

/// `rider_claim(...)`: the same order after the rider took it, one card per
/// bag, which is the only place the customer's details first appear.
const String riderClaimPayload = r'''{"parts": [{"lines": [{"note": "no onions", "name_ar": "مشويات مشكلة", "name_en": "Mixed grill", "quantity": 1, "variant_ar": "وجبة", "variant_en": "Meal"}], "note": "Please ring twice, the lift is broken.", "number": "MK-000008", "status": "ready", "part_id": "c0a14000-0000-4000-8000-000000000001", "ready_at": "2026-12-09T14:59:15.044844+02:00", "placed_at": "2026-12-09T14:59:15.044844+02:00", "scheduled_for": null, "branch_name": "Downtown", "server_time": "2026-12-09T14:59:15.044844+02:00", "address_line": "12 Nile St", "address_note": null, "address_floor": null, "branch_phones": ["0223456789"], "cash_piasters": 1000, "customer_name": "Nour Hassan", "branch_address": "5 Talaat Harb St", "customer_phone": "01012345678", "items_piasters": 1000, "payment_method": "cash", "vendor_name_ar": "مشويات النيل", "vendor_name_en": "Nile Grill", "branch_location": {"lat": 30.05, "lon": 31.24}, "address_landmark": null, "address_apartment": null, "customer_location": null, "delivery_fee_piasters": 3125, "other_parts_in_flight": true, "delivery_fee_collected": false, "cash_to_collect_piasters": null, "order_id": "c0a13000-0000-4000-8000-000000000001", "order_status": "ready", "order_cash_piasters": 9125}, {"lines": [{"note": null, "name_ar": "مياه", "name_en": "Water", "quantity": 10, "variant_ar": "زجاجة", "variant_en": "Bottle"}], "note": "Please ring twice, the lift is broken.", "number": "MK-000008", "status": "ready", "part_id": "c0a14000-0000-4000-8000-000000000002", "ready_at": "2026-12-09T14:59:15.044844+02:00", "placed_at": "2026-12-09T14:59:15.044844+02:00", "scheduled_for": null, "branch_name": "Zamalek", "server_time": "2026-12-09T14:59:15.044844+02:00", "address_line": "12 Nile St", "address_note": null, "address_floor": null, "branch_phones": ["0223456790"], "cash_piasters": 5000, "customer_name": "Nour Hassan", "branch_address": "12 26 July St", "customer_phone": "01012345678", "items_piasters": 5000, "payment_method": "cash", "vendor_name_ar": "بقالة النور", "vendor_name_en": "Noor Market", "branch_location": {"lat": 30.06, "lon": 31.22}, "address_landmark": null, "address_apartment": null, "customer_location": null, "delivery_fee_piasters": 3125, "other_parts_in_flight": true, "delivery_fee_collected": false, "cash_to_collect_piasters": null, "order_id": "c0a13000-0000-4000-8000-000000000001", "order_status": "ready", "order_cash_piasters": 9125}], "order_id": "c0a13000-0000-4000-8000-000000000001"}''';

/// `rider_orders()` right after the claim: both bags at ready, one per vendor.
const String riderOrdersPayload = r'''{"orders": [{"lines": [{"note": "no onions", "name_ar": "مشويات مشكلة", "name_en": "Mixed grill", "quantity": 1, "variant_ar": "وجبة", "variant_en": "Meal"}], "note": "Please ring twice, the lift is broken.", "number": "MK-000008", "status": "ready", "part_id": "c0a14000-0000-4000-8000-000000000001", "ready_at": "2026-12-09T14:59:15.044844+02:00", "placed_at": "2026-12-09T14:59:15.044844+02:00", "scheduled_for": null, "branch_name": "Downtown", "server_time": "2026-12-09T14:59:15.044844+02:00", "address_line": "12 Nile St", "address_note": null, "address_floor": null, "branch_phones": ["0223456789"], "cash_piasters": 1000, "customer_name": "Nour Hassan", "branch_address": "5 Talaat Harb St", "customer_phone": "01012345678", "items_piasters": 1000, "payment_method": "cash", "vendor_name_ar": "مشويات النيل", "vendor_name_en": "Nile Grill", "branch_location": {"lat": 30.05, "lon": 31.24}, "address_landmark": null, "address_apartment": null, "customer_location": null, "delivery_fee_piasters": 3125, "other_parts_in_flight": true, "delivery_fee_collected": false, "cash_to_collect_piasters": null, "order_id": "c0a13000-0000-4000-8000-000000000001", "order_status": "ready", "order_cash_piasters": 9125}, {"lines": [{"note": null, "name_ar": "مياه", "name_en": "Water", "quantity": 10, "variant_ar": "زجاجة", "variant_en": "Bottle"}], "note": "Please ring twice, the lift is broken.", "number": "MK-000008", "status": "ready", "part_id": "c0a14000-0000-4000-8000-000000000002", "ready_at": "2026-12-09T14:59:15.044844+02:00", "placed_at": "2026-12-09T14:59:15.044844+02:00", "scheduled_for": null, "branch_name": "Zamalek", "server_time": "2026-12-09T14:59:15.044844+02:00", "address_line": "12 Nile St", "address_note": null, "address_floor": null, "branch_phones": ["0223456790"], "cash_piasters": 5000, "customer_name": "Nour Hassan", "branch_address": "12 26 July St", "customer_phone": "01012345678", "items_piasters": 5000, "payment_method": "cash", "vendor_name_ar": "بقالة النور", "vendor_name_en": "Noor Market", "branch_location": {"lat": 30.06, "lon": 31.22}, "address_landmark": null, "address_apartment": null, "customer_location": null, "delivery_fee_piasters": 3125, "other_parts_in_flight": true, "delivery_fee_collected": false, "cash_to_collect_piasters": null, "order_id": "c0a13000-0000-4000-8000-000000000001", "order_status": "ready", "order_cash_piasters": 9125}], "server_time": "2026-12-09T14:59:15.044844+02:00", "has_active_part": true}''';

/// `rider_order_action(part, 'picked_up')`: the bag it moved, with its new
/// step, and the other bag of the same order untouched.
const String riderActionPayload = r'''{"lines": [{"note": "no onions", "name_ar": "مشويات مشكلة", "name_en": "Mixed grill", "quantity": 1, "variant_ar": "وجبة", "variant_en": "Meal"}], "note": "Please ring twice, the lift is broken.", "number": "MK-000008", "status": "picked_up", "part_id": "c0a14000-0000-4000-8000-000000000001", "ready_at": "2026-12-09T14:59:15.044844+02:00", "placed_at": "2026-12-09T14:59:15.044844+02:00", "scheduled_for": null, "branch_name": "Downtown", "server_time": "2026-12-09T14:59:15.044844+02:00", "address_line": "12 Nile St", "address_note": null, "address_floor": null, "branch_phones": ["0223456789"], "cash_piasters": 1000, "customer_name": "Nour Hassan", "branch_address": "5 Talaat Harb St", "customer_phone": "01012345678", "items_piasters": 1000, "payment_method": "cash", "vendor_name_ar": "مشويات النيل", "vendor_name_en": "Nile Grill", "branch_location": {"lat": 30.05, "lon": 31.24}, "address_landmark": null, "address_apartment": null, "customer_location": null, "delivery_fee_piasters": 3125, "other_parts_in_flight": true, "delivery_fee_collected": false, "cash_to_collect_piasters": null, "order_id": "c0a13000-0000-4000-8000-000000000001", "order_status": "ready", "order_cash_piasters": 9125}''';

/// `rider_orders()` after that step: the same order, one bag picked up and the
/// other still waiting in its kitchen.
const String riderOrdersTwoStepsPayload = r'''{"orders": [{"lines": [{"note": "no onions", "name_ar": "مشويات مشكلة", "name_en": "Mixed grill", "quantity": 1, "variant_ar": "وجبة", "variant_en": "Meal"}], "note": "Please ring twice, the lift is broken.", "number": "MK-000008", "status": "picked_up", "part_id": "c0a14000-0000-4000-8000-000000000001", "ready_at": "2026-12-09T14:59:15.044844+02:00", "placed_at": "2026-12-09T14:59:15.044844+02:00", "scheduled_for": null, "branch_name": "Downtown", "server_time": "2026-12-09T14:59:15.044844+02:00", "address_line": "12 Nile St", "address_note": null, "address_floor": null, "branch_phones": ["0223456789"], "cash_piasters": 1000, "customer_name": "Nour Hassan", "branch_address": "5 Talaat Harb St", "customer_phone": "01012345678", "items_piasters": 1000, "payment_method": "cash", "vendor_name_ar": "مشويات النيل", "vendor_name_en": "Nile Grill", "branch_location": {"lat": 30.05, "lon": 31.24}, "address_landmark": null, "address_apartment": null, "customer_location": null, "delivery_fee_piasters": 3125, "other_parts_in_flight": true, "delivery_fee_collected": false, "cash_to_collect_piasters": null, "order_id": "c0a13000-0000-4000-8000-000000000001", "order_status": "ready", "order_cash_piasters": 9125}, {"lines": [{"note": null, "name_ar": "مياه", "name_en": "Water", "quantity": 10, "variant_ar": "زجاجة", "variant_en": "Bottle"}], "note": "Please ring twice, the lift is broken.", "number": "MK-000008", "status": "ready", "part_id": "c0a14000-0000-4000-8000-000000000002", "ready_at": "2026-12-09T14:59:15.044844+02:00", "placed_at": "2026-12-09T14:59:15.044844+02:00", "scheduled_for": null, "branch_name": "Zamalek", "server_time": "2026-12-09T14:59:15.044844+02:00", "address_line": "12 Nile St", "address_note": null, "address_floor": null, "branch_phones": ["0223456790"], "cash_piasters": 5000, "customer_name": "Nour Hassan", "branch_address": "12 26 July St", "customer_phone": "01012345678", "items_piasters": 5000, "payment_method": "cash", "vendor_name_ar": "بقالة النور", "vendor_name_en": "Noor Market", "branch_location": {"lat": 30.06, "lon": 31.22}, "address_landmark": null, "address_apartment": null, "customer_location": null, "delivery_fee_piasters": 3125, "other_parts_in_flight": true, "delivery_fee_collected": false, "cash_to_collect_piasters": null, "order_id": "c0a13000-0000-4000-8000-000000000001", "order_status": "ready", "order_cash_piasters": 9125}], "server_time": "2026-12-09T14:59:15.044844+02:00", "has_active_part": true}''';

/// `rider_drop_order(part)`: the bag handed back, the order it belonged to and
/// whether it went back to the pool.
const String riderDropPayload = r'''{"parts": ["c0a14000-0000-4000-8000-000000000003"], "number": "MK-000009", "order_id": "c0a13000-0000-4000-8000-000000000002", "server_time": "2026-12-09T14:59:15.044844+02:00", "returned_to_pool": true}''';

/// The `sqlerrm` each refusal raises (`raise exception 'rider_order:<code>'`,
/// SQLSTATE P0001), read back from the database. PostgREST carries it in the
/// `message` of its error body, which is what the clients match on.
const String riderRefusalAfterPickup = 'rider_order:after_pickup';
const String riderRefusalWrongStep = 'rider_order:wrong_step';
const String riderRefusalAlreadyTaken = 'rider_order:already_taken';
const String riderRefusalNotARider = 'rider_order:not_a_rider';
const String riderRefusalNotSignedIn = 'rider_order:not_signed_in';

/// The rest of the `rider_order:` family, each read from the database that
/// raised it: a rider at the claim cap, an offline rider, a vendor's own rider,
/// and a bag that is not the caller's.
const String riderRefusalTooManyActive = 'rider_order:too_many_active';
const String riderRefusalNotOnline = 'rider_order:not_online';
const String riderRefusalVendorRider = 'rider_order:vendor_rider';
const String riderRefusalNotYourOrder = 'rider_order:not_your_order';

/// `rider_shift_summary()` as 0188 builds it: the open shift of the rider the
/// other fixtures belong to, three deliveries into the day.
///
/// Written from the migration's own jsonb_build_object rather than recorded
/// from a database, because this environment has no Postgres server - the same
/// exception, and for the same reason, as the 0161 fields above. The gate it
/// feeds is `tools/check_client_fixtures.py`, which compares these keys with
/// the keys the last definition of the function builds, so a renamed field
/// fails there before it reaches a phone.
const String riderShiftPayload =
    r'''{"shift_id": "9a0e0000-0000-4000-8000-000000000001", "started_at": "2026-12-15T05:12:00+00:00", "ended_at": null, "is_open": true, "is_online": true, "has_rider_row": true, "orders": 3, "collected": 12400, "earned": 2500, "net": 9900, "settlement_id": null, "settled_at": null, "settled_amount": null, "balance": 9900}''';
