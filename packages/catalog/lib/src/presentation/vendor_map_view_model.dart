import 'package:flutter/foundation.dart';
import 'package:location/location.dart';

import '../domain/catalog_repository.dart';
import '../domain/vendor.dart';

/// The vendor map's state: which shops can be pinned, and which one the
/// customer has opened.
///
/// No widgets and no context, so it is testable with a plain Dart test: the
/// view only renders this and forwards taps.
class VendorMapViewModel extends ChangeNotifier {
  VendorMapViewModel({
    required this._repository,
    this.customerPoint,
    this.coverage = MapCoverage.northSinai,
  });


  final CatalogRepository _repository;

  /// The customer's own point, when the caller has one. It is what makes the
  /// distance on a card mean something; without it the cards show none rather
  /// than a made-up one.
  final LocationFix? customerPoint;

  /// The ground the tile archive holds. A shop outside it cannot be drawn, so
  /// it is not a pin: the map has no tiles there and a camera on it would only
  /// report that the map did not load.
  final MapCoverage coverage;

  List<Vendor> _vendors = const [];
  bool _loading = true;
  bool _failed = false;
  String? _selectedId;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  /// Vendors that can be drawn, nearest first when the server gave distances.
  ///
  /// A vendor is drawable when it has a branch point and that point is inside
  /// [coverage]. A vendor with no point is not a pin, and neither is one whose
  /// point the archive does not cover: both are counted in [unplaced] and the
  /// screen says how many, rather than pinning one at zero degrees and dragging
  /// the camera out to ground with no tiles.
  List<Vendor> get pinned {
    final withPoint = _vendors.where(_isDrawable).toList();
    withPoint.sort((a, b) {
      final da = a.distanceMeters;
      final db = b.distanceMeters;
      if (da == null || db == null) return 0;
      return da.compareTo(db);
    });
    return withPoint;
  }

  /// How many shops cannot be drawn: no branch point, or a point outside the
  /// ground the archive covers.
  int get unplaced => _vendors.where((v) => !_isDrawable(v)).length;

  /// Whether the map has any shop at all, drawn or not. A screen with none says
  /// something different from one whose shops are all off the map.
  bool get anyVendors => _vendors.isNotEmpty;

  bool _isDrawable(Vendor vendor) =>
      vendor.hasPoint &&
      coverage.covers(lat: vendor.latitude!, lon: vendor.longitude!);

  bool get loading => _loading;

  bool get failed => _failed;

  /// The vendor whose card is open, or null when no pin is chosen.
  Vendor? get selected {
    final id = _selectedId;
    if (id == null) return null;
    for (final vendor in _vendors) {
      if (vendor.id == id) return vendor;
    }
    return null;
  }

  /// The point the map opens on: the customer's own when it is inside the
  /// archive, else the nearest pinned shop, else nothing - and a screen with
  /// nothing has no map to open.
  LocationFix? get centre {
    final own = customerPoint;
    if (own != null &&
        own.isUsable &&
        coverage.covers(lat: own.latitude, lon: own.longitude)) {
      return own;
    }
    for (final vendor in pinned) {
      return LocationFix(latitude: vendor.latitude!, longitude: vendor.longitude!);
    }
    return null;
  }

  /// Reads the shops to pin. A failure is a state the screen says, not an
  /// exception it lets through: the map is still usable without pins.
  Future<void> load() async {
    _loading = true;
    _failed = false;
    _emit();
    try {
      final vendors = await _repository.fetchVendorsForMap(
        nearLat: customerPoint?.latitude,
        nearLon: customerPoint?.longitude,
      );
      _vendors = vendors;
      _failed = false;
    } on Object {
      _vendors = const [];
      _failed = true;
    }
    _loading = false;
    _emit();
  }

  /// A pin tap: opens that shop's card, or closes it when it is the one
  /// already open.
  void select(String vendorId) {
    _selectedId = _selectedId == vendorId ? null : vendorId;
    _emit();
  }

  /// The card's close control.
  void clearSelection() {
    if (_selectedId == null) return;
    _selectedId = null;
    _emit();
  }
}
