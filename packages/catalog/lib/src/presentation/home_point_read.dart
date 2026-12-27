import 'package:location/location.dart';

import '../domain/catalog_repository.dart';
import '../domain/home_data.dart';

/// Where the customer is, and the home read measured from that point.
///
/// The point travels with the address: both are the same row, and the map
/// cannot measure anything without it. A loader that fails or is missing means
/// no point, which means no distance rather than a distance from somewhere
/// nobody chose.
class HomePointRead {
  HomePointRead({
    required this.repository,
    required this.coverage,
    required this.loadPoint,
  });

  final CatalogRepository repository;
  final MapCoverage coverage;

  /// The composition root's address point, or null on a build without one.
  final Future<LocationFix?> Function()? loadPoint;

  LocationFix? _point;

  /// The point the cards are measured from, or null when there is none.
  LocationFix? get point => _point;

  /// Asks the address book where the customer is now. The point moves when the
  /// address does: reading it once at first load left every card measuring from
  /// the place the customer had chosen at sign-up, while the header said the
  /// new one.
  Future<void> refreshPoint() async {
    final load = loadPoint;
    if (load == null) {
      _point = null;
      return;
    }
    try {
      _point = await load();
    } on Object {
      _point = null;
    }
  }

  /// The home read, measured from the customer's own point when the address
  /// book gave one: every card then carries the same distance the map shows,
  /// from the same column. No point, no distance, and the card says nothing
  /// rather than measuring from a place nobody chose.
  Future<HomeData> read() {
    final point = _point;
    final served =
        point != null &&
        coverage.covers(lat: point.latitude, lon: point.longitude);
    return repository.fetchHome(
      nearLat: served ? point.latitude : null,
      nearLon: served ? point.longitude : null,
    );
  }
}
