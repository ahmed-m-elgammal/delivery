import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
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
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) async =>
      throw UnimplementedError();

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
    final opening = model.opening;
    expect(opening?.centre.latitude, 31.10);
    expect(opening?.centre.longitude, 33.70);
    expect(opening?.zoom, 14.5);
  });

  test('without a customer point the map opens on the area the shops sit '
      'in', () async {
    final model = VendorMapViewModel(
      repository: _Repo([
        _vendor('far', lat: 31.2, lon: 33.9, distance: 4200),
        _vendor('near', lat: 31.13, lon: 33.79, distance: 400),
      ]),
    );
    await model.load();
    final opening = model.opening;
    // the centre is only the camera's starting point; the area is what the map
    // really opens on, so it has to hold every shop the map draws
    expect(opening?.centre.latitude, closeTo(31.165, 1e-6));
    expect(opening?.centre.longitude, closeTo(33.845, 1e-6));
    expect(opening?.zoom, 15.0);
    final area = opening!.bounds!;
    expect(area.contains(const LatLng(31.2, 33.9)), isTrue);
    expect(area.contains(const LatLng(31.13, 33.79)), isTrue);
  });

  test('two shops thirteen kilometres apart both fall inside the opening '
      'area', () async {
    // 0.117 degrees of latitude is about 13 km: the pair that used to open on
    // the empty ground between them at a fixed z15, showing neither
    final model = VendorMapViewModel(
      repository: _Repo([
        _vendor('south', lat: 31.1316, lon: 33.7984),
        _vendor('north', lat: 31.2486, lon: 33.7984),
      ]),
    );
    await model.load();
    final area = model.opening!.bounds!;
    expect(area.contains(const LatLng(31.1316, 33.7984)), isTrue);
    expect(area.contains(const LatLng(31.2486, 33.7984)), isTrue);
    expect(
      area.north - area.south,
      closeTo(0.117, 1e-6),
      reason: 'the area spans the pair, not a point between them',
    );
  });

  test('a single shop opens on that shop', () async {
    final model = VendorMapViewModel(
      repository: _Repo([_vendor('only', lat: 31.1316, lon: 33.7984)]),
    );
    await model.load();
    final opening = model.opening;
    expect(opening?.centre.latitude, 31.1316);
    expect(opening?.centre.longitude, 33.7984);
    expect(opening?.zoom, inInclusiveRange(14.5, 15.0));
  });

  test(
    'a shop further out still falls inside the opening area',
    () async {
      const aLat = 31.1316;
      const aLon = 33.7984;
      const bLat = 31.1322;
      const bLon = 33.7992;
      const farLat = 31.4;
      const farLon = 34.3;
      final model = VendorMapViewModel(
        repository: _Repo([
          _vendor('a', lat: aLat, lon: aLon),
          _vendor('far', lat: farLat, lon: farLon),
          _vendor('b', lat: bLat, lon: bLon),
        ]),
      );
      await model.load();
      final area = model.opening!.bounds!;
      for (final point in const [
        LatLng(aLat, aLon),
        LatLng(bLat, bLon),
        LatLng(farLat, farLon),
      ]) {
        expect(
          area.contains(point),
          isTrue,
          reason: 'every pin the map draws is inside what it opens on',
        );
      }
      expect(area.north, closeTo(farLat, 1e-6));
      expect(area.east, closeTo(farLon, 1e-6));
    },
  );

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

  test(
    'nothing to pin means no centre, so the screen shows its empty state',
    () async {
      final model = VendorMapViewModel(repository: _Repo([_vendor('a')]));
      await model.load();
      expect(model.pinned, isEmpty);
      expect(model.opening, isNull);
    },
  );

  // The map draws one tile archive, and the archive holds one box of ground.
  // A shop outside it is not a pin: there are no tiles under it, so a camera
  // fitted to it opens on blank ground and the screen can only report that the
  // map did not load. That is the report this rule answers.

  test('a shop outside the archive is not a pin, and is counted', () async {
    final model = VendorMapViewModel(
      repository: _Repo([
        // Arish, inside the archive
        _vendor('arish', lat: 31.1316, lon: 33.7984),
        // Heliopolis, about 250 km outside it
        _vendor('heliopolis', lat: 30.0915, lon: 31.3272),
      ]),
    );
    await model.load();
    expect(model.pinned.map((v) => v.id), [
      'arish',
    ], reason: 'the camera must not be dragged out to ground with no tiles');
    expect(
      model.unplaced,
      1,
      reason: 'the shop is still there, it is just not on this map',
    );
    expect(
      model.opening?.centre.latitude,
      31.1316,
      reason: 'the map opens on the pin that can be drawn',
    );
  });

  test(
    'a customer outside the archive still opens the map where the shops are',
    () async {
      final model = VendorMapViewModel(
        repository: _Repo([_vendor('arish', lat: 31.1316, lon: 33.7984)]),
        customerPoint: const LocationFix(latitude: 30.0915, longitude: 31.3272),
      );
      await model.load();
      expect(model.opening?.centre.latitude, 31.1316);
      expect(model.opening?.zoom, inInclusiveRange(14.5, 15.0));
    },
  );

  test('no shop on the map area is an empty map, not a failure', () async {
    final model = VendorMapViewModel(
      repository: _Repo([
        _vendor('heliopolis', lat: 30.0915, lon: 31.3272),
        _vendor('nasr-city', lat: 30.056, lon: 31.34),
      ]),
    );
    await model.load();
    expect(model.pinned, isEmpty);
    expect(model.unplaced, 2);
    expect(
      model.anyVendors,
      isTrue,
      reason: 'the screen says "no shop in the map area", not "no shop has a location"',
    );
    expect(
      model.failed,
      isFalse,
      reason: 'a map with nothing on it is not a map that failed',
    );
  });

  test('no shop at all is told apart from no shop on the map', () async {
    final model = VendorMapViewModel(repository: _Repo(const []));
    await model.load();
    expect(model.unplaced, 0);
    expect(model.anyVendors, isFalse);
  });

  test('the box is the one the archive was cut over', () {
    const coverage = MapCoverage.northSinai;
    expect(coverage.covers(lat: 31.1316, lon: 33.7984), isTrue);
    expect(coverage.covers(lat: 30.0915, lon: 31.3272), isFalse);
    // the edges count: a tile that covers the edge exists
    expect(coverage.covers(lat: 29.90, lon: 32.20), isTrue);
    expect(coverage.covers(lat: 31.52, lon: 34.93), isTrue);
    // the transposed pair lands off the coast, which is the whole defect
    expect(coverage.covers(lat: 31.3272, lon: 30.0915), isFalse);
  });
}
