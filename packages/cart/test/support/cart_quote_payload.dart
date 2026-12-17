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
library;

/// `quote_cart(...)` for a two-vendor cart in flat fee mode. 0167 added
/// `lines`, the same resolution the total is summed from, one entry per
/// selection; these two are plain lines with no options.
///: 14000 of food,
/// and a 3125 fee (the 2500 base plus 25 percent for the second vendor).
const String cartQuotePayload =
    r'''{"legs": [{"gap_km": null, "distance_km": 0}, {"gap_km": null, "distance_km": 0}], "mode": "flat", "total": 17125, "items_total": 14000, "delivery_fee": 3125, "out_of_range": false, "vendor_count": 2, "lines": [{"quantity": 1, "options": [], "unit_price": 7000, "line_total": 7000, "item_id": "d1a00000-0000-4000-8000-000000000001", "variant_id": "d1b00000-0000-4000-8000-000000000001", "name": {"ar": "شاورما", "en": "Shawarma"}, "variant_label": {}}, {"quantity": 1, "options": [], "unit_price": 7000, "line_total": 7000, "item_id": "d1a00000-0000-4000-8000-000000000002", "variant_id": "d1b00000-0000-4000-8000-000000000002", "name": {"ar": "برجر", "en": "Burger"}, "variant_label": {}}]}''';
