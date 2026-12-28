import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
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

  /// The zoom the map falls back to when it has no area to fit: the camera
  /// still needs a starting number, and [bounds] is what it really opens on.
  static const clusterZoom = 15.0;

  /// The fit floor both fits share: CameraFit.bounds' own default, named so
  /// the opening view and the Fit all control cannot drift apart.
  static const fitMinZoom = 0.0;

  /// The opening view's ceiling: the archive's last native zoom. A single shop
  /// is a point to fit, and fitting it would otherwise open at the Fit all
  /// ceiling - street level, with no map around it. Fit all may go closer
  /// because the customer asked for it; the opening view may not.
  static const openingMaxZoom = 15.0;

  /// Where the map opens: the customer's own point when it is inside the
  /// archive, else the area every pinned shop sits in, else nothing - and a
  /// screen with nothing has no map to open.
  ///
  /// The fallback used to be the centroid of the two closest shops at a fixed
  /// z15. Two shops 13 km apart then opened on the empty ground between them,
  /// showing neither: at z15 that ground fills the screen and both pins sit
  /// outside it. [bounds] is what the screen fits instead, and it is every
  /// pinned shop rather than the closest pair, so the opening view holds all of
  /// them the same way the Fit all control does.
  ({LocationFix centre, double zoom, LatLngBounds? bounds})? get opening {
    final own = customerPoint;
    if (own != null &&
        own.isUsable &&
        coverage.covers(lat: own.latitude, lon: own.longitude)) {
      return (centre: own, zoom: customerZoom, bounds: null);
    }
    final shops = pinned;
    if (shops.isEmpty) return null;
    return (
      centre: _centroid(shops),
      zoom: clusterZoom,
      bounds: LatLngBounds.fromPoints([
        for (final shop in shops) LatLng(shop.latitude!, shop.longitude!),
      ]),
    );
  }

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
