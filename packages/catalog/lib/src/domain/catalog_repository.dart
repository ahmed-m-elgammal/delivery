import 'home_data.dart';
import 'vendor.dart';
import 'vendor_page_data.dart';

/// How the catalog feature loads its data. The Supabase-backed
/// implementation lands with the catalog data backlog item; the
/// screens depend only on this interface.
abstract class CatalogRepository {
  /// Const so a fake or a preview can be const, which is how the screens
  /// take it in tests.
  const CatalogRepository();

  Future<HomeData> fetchHome();

  Future<VendorPageData> fetchVendor(String vendorId);

  /// The vendors to draw as pins: the same active vendors the home list shows,
  /// each carrying its branch's point, and - when [nearLat] and [nearLon] are
  /// given - how far that point is from the customer's own address. Vendors
  /// without a point come back too, with [Vendor.hasPoint] false, so the screen
  /// decides whether to say how many it could not place.
  ///
  /// The default is the home list without a point, which is what a fake or a
  /// preview wants: it compiles, it draws the screen's empty state, and it does
  /// not pretend to have coordinates it does not have.
  Future<List<Vendor>> fetchVendorsForMap({
    double? nearLat,
    double? nearLon,
  }) async => (await fetchHome()).vendors;
}
