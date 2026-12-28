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

  /// How close the map opens when centred on the customer's own point.
  static const customerZoom = 14.5;

  /// How close the map opens on the densest group of pinned shops.
  static const clusterZoom = 15.0;

  /// Where the map opens: the customer's own point when it is inside the
  /// archive, else the densest group of two or three pinned shops, else
  /// nothing - and a screen with nothing has no map to open.
  ({LocationFix centre, double zoom})? get opening {
    final own = customerPoint;
    if (own != null &&
        own.isUsable &&
        coverage.covers(lat: own.latitude, lon: own.longitude)) {
      return (centre: own, zoom: customerZoom);
    }
    final shops = pinned;
    if (shops.isEmpty) return null;
    return (centre: _centroid(_densestCluster(shops)), zoom: clusterZoom);
  }

  /// The tightest pair of pinned shops, plus the nearest third shop when it
  /// sits within twice the pair's gap: two shops next door to each other should
  /// hold the camera even if a third is across the city.
  List<Vendor> _densestCluster(List<Vendor> shops) {
    if (shops.length == 1) return shops;
    var first = 0;
    var second = 1;
    var closestKm = double.infinity;
    for (var i = 0; i < shops.length; i++) {
      for (var j = i + 1; j < shops.length; j++) {
        final km = haversineKm(_pointOf(shops[i]), _pointOf(shops[j]));
        if (km < closestKm) {
          closestKm = km;
          first = i;
          second = j;
        }
      }
    }
    if (shops.length == 2) return [shops[first], shops[second]];
    final pairCentre = _centroid([shops[first], shops[second]]);
    var third = -1;
    var thirdKm = double.infinity;
    for (var i = 0; i < shops.length; i++) {
      if (i == first || i == second) continue;
      final km = haversineKm(pairCentre, _pointOf(shops[i]));
      if (km < thirdKm) {
        thirdKm = km;
        third = i;
      }
    }
    if (thirdKm <= closestKm * 2) {
      return [shops[first], shops[second], shops[third]];
    }
    return [shops[first], shops[second]];
  }

  LocationFix _pointOf(Vendor vendor) =>
      LocationFix(latitude: vendor.latitude!, longitude: vendor.longitude!);

  LocationFix _centroid(List<Vendor> shops) {
    var lat = 0.0;
    var lon = 0.0;
    for (final shop in shops) {
      lat += shop.latitude!;
      lon += shop.longitude!;
    }
    return LocationFix(
      latitude: lat / shops.length,
      longitude: lon / shops.length,
    );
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
