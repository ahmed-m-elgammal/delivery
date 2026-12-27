/// Raw rows behind the catalog screens. The Supabase implementation is the
/// only code that talks to the backend; the mapper and the repository work on
/// these plain maps, so they are unit-testable with no network.
abstract interface class CatalogGateway {
  /// Rows from `catalog_vendor_cards()` (0034, extended in 0228): every active
  /// vendor, or only [vendorId] when given. Each row carries its category
  /// names, its next opening as Cairo wall-clock time, and - since 0228 - the
  /// branch's point as `lat`/`lon`. Passing [nearLat] and [nearLon] also
  /// returns `distance_m` per row, which is what the vendor map's cards show.
  Future<List<Map<String, dynamic>>> vendorCards({
    String? vendorId,
    double? nearLat,
    double? nearLon,
  });

  /// Browse categories: the active `vendor_types` rows (code, name).
  Future<List<Map<String, dynamic>>> vendorTypes();

  /// One vendor's live menu.
  Future<VendorMenuRows> vendorMenu(String vendorId);

  /// Rows from `vendor_page_hours()` (0163): one per active branch, each with
  /// the week in Cairo wall-clock times and the closure covering now.
  Future<List<Map<String, dynamic>>> vendorHours(String vendorId);
}

/// The rows of one vendor page.
class VendorMenuRows {
  const VendorMenuRows({
    required this.categories,
    required this.items,
    required this.branches,
    this.branchError,
  });

  /// `categories`: id, name, sort_order.
  final List<Map<String, dynamic>> categories;

  /// `items` with embedded `item_variants` and `item_option_groups`, whose
  /// `option_groups` carry their `options` and each option's per-variant price
  /// override. One read, so the menu row and the item page never disagree about
  /// what an item offers.
  final List<Map<String, dynamic>> items;

  /// Active `vendor_branches`: address, phones.
  final List<Map<String, dynamic>> branches;

  /// What the branch read threw, when it threw. Kept rather than dropped: the
  /// page shows the branch's address, and a read that failed must say so
  /// instead of letting the page print "no address" as a fact (27 Dec).
  final Object? branchError;
}
