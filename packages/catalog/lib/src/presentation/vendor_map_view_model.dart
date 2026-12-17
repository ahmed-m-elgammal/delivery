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
  });


  final CatalogRepository _repository;

  /// The customer's own point, when the caller has one. It is what makes the
  /// distance on a card mean something; without it the cards show none rather
  /// than a made-up one.
  final LocationFix? customerPoint;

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
  /// A vendor with no branch point is not a pin: it is counted in [unplaced]
  /// and the screen says how many, rather than pinning it at zero degrees.
  List<Vendor> get pinned {
    final withPoint = _vendors.where((v) => v.hasPoint).toList();
    withPoint.sort((a, b) {
      final da = a.distanceMeters;
      final db = b.distanceMeters;
      if (da == null || db == null) return 0;
      return da.compareTo(db);
    });
    return withPoint;
  }

  /// How many active vendors have no point to draw.
  int get unplaced => _vendors.where((v) => !v.hasPoint).length;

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

  /// The point the map opens on: the customer's own, else the nearest pinned
  /// shop, else nothing - and a screen with nothing has no map to open.
  LocationFix? get centre {
    final own = customerPoint;
    if (own != null && own.isUsable) return own;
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
