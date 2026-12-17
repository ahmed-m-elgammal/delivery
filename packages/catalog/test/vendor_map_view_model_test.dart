import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

/// A repository that answers the map's read and nothing else, so the test says
/// what it is testing.
class _Repo extends CatalogRepository {
  _Repo(this.vendors, {this.fail = false});

  final List<Vendor> vendors;
  final bool fail;
  double? askedLat;
  double? askedLon;

  @override
  Future<HomeData> fetchHome() async => throw UnimplementedError();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async =>
      throw UnimplementedError();

  @override
  Future<List<Vendor>> fetchVendorsForMap({
    double? nearLat,
    double? nearLon,
  }) async {
    askedLat = nearLat;
    askedLon = nearLon;
    if (fail) throw StateError('the catalog is down');
    return vendors;
  }
}

Vendor _vendor(
  String id, {
  double? lat,
  double? lon,
  double? distance,
  bool open = true,
}) => Vendor(
  id: id,
  nameEn: id,
  nameAr: id,
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 20,
  deliveryFeePiasters: 2500,
  status: open ? VendorStatus.open : VendorStatus.closed,
  hoursLineEn: '',
  hoursLineAr: '',
  categoriesEn: const [],
  categoriesAr: const [],
  fleet: DeliveryFleet.marketak,
  latitude: lat,
  longitude: lon,
  distanceMeters: distance,
);

void main() {
  test('only vendors with a point are pins, the rest are counted', () async {
    final model = VendorMapViewModel(
      repository: _Repo([
        _vendor('a', lat: 31.13, lon: 33.79),
        _vendor('b'),
        _vendor('c', lat: 31.14, lon: 33.80),
      ]),
    );
    await model.load();
    expect(model.pinned.map((v) => v.id), ['a', 'c']);
    expect(model.unplaced, 1);
    expect(model.loading, isFalse);
    expect(model.failed, isFalse);
  });

  test('pins are nearest first when the server gave distances', () async {
    final model = VendorMapViewModel(
      repository: _Repo([
        _vendor('far', lat: 31.2, lon: 33.9, distance: 4200),
        _vendor('near', lat: 31.13, lon: 33.79, distance: 400),
        _vendor('middle', lat: 31.15, lon: 33.85, distance: 1800),
      ]),
    );
    await model.load();
    expect(model.pinned.map((v) => v.id), ['near', 'middle', 'far']);
  });

  test('the customer point is what the distance is measured from', () async {
    final repository = _Repo([_vendor('a', lat: 31.13, lon: 33.79)]);
    final model = VendorMapViewModel(
      repository: repository,
      customerPoint: const LocationFix(latitude: 31.10, longitude: 33.70),
    );
    await model.load();
    expect(repository.askedLat, 31.10);
    expect(repository.askedLon, 33.70);
    // and the map opens on the customer, not on a shop
    expect(model.centre?.latitude, 31.10);
  });

  test('without a customer point the map opens on the nearest shop', () async {
    final model = VendorMapViewModel(
      repository: _Repo([
        _vendor('far', lat: 31.2, lon: 33.9, distance: 4200),
        _vendor('near', lat: 31.13, lon: 33.79, distance: 400),
      ]),
    );
    await model.load();
    expect(model.centre?.latitude, 31.13);
  });

  test('a pin tap opens that card, and the same tap closes it', () async {
    final model = VendorMapViewModel(
      repository: _Repo([
        _vendor('a', lat: 31.13, lon: 33.79),
        _vendor('b', lat: 31.14, lon: 33.80),
      ]),
    );
    await model.load();
    expect(model.selected, isNull);
    model.select('a');
    expect(model.selected?.id, 'a');
    model.select('b');
    expect(model.selected?.id, 'b');
    model.select('b');
    expect(model.selected, isNull);
    model.select('a');
    model.clearSelection();
    expect(model.selected, isNull);
  });

  test('a failed read is a state the screen says, not an exception', () async {
    final model = VendorMapViewModel(repository: _Repo(const [], fail: true));
    await model.load();
    expect(model.failed, isTrue);
    expect(model.pinned, isEmpty);
    expect(model.loading, isFalse);
  });

  test('nothing to pin means no centre, so the screen shows its empty state',
      () async {
    final model = VendorMapViewModel(repository: _Repo([_vendor('a')]));
    await model.load();
    expect(model.pinned, isEmpty);
    expect(model.centre, isNull);
  });
}
