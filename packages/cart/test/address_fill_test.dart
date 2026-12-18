import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';

/// What "the same door" means, and what a correction is keyed by.
///
/// Both are tolerances rather than measurements: forty metres is about a
/// building and its yard, and the correction cell is deliberately coarser, so a
/// phone that lands a few metres off still finds the line the customer wrote.
void main() {
  const arish = LocationFix(latitude: 31.1316, longitude: 33.8033);

  CustomerAddress address(String id, double? lat, double? lon) => CustomerAddress(
    id: id,
    line: 'line $id',
    phone: '01000000000',
    latitude: lat,
    longitude: lon,
  );

  test('an address inside forty metres is the same door', () {
    // about 11 m north of the pin
    final near = address('near', 31.1317, 33.8033);
    expect(savedAddressAt([near], arish)?.id, 'near');
  });

  test('an address a hundred metres away is a different door', () {
    // about 100 m north: the next building, not this one
    final far = address('far', 31.1325, 33.8033);
    expect(savedAddressAt([far], arish), isNull);
  });

  test('the nearest of two addresses in one building wins', () {
    final further = address('further', 31.1319, 33.8033);
    final nearest = address('nearest', 31.13165, 33.8033);
    expect(savedAddressAt([further, nearest], arish)?.id, 'nearest');
  });

  test('an address saved without a point is never a match', () {
    // 0175 allows a typed address with no point; null is not zero
    expect(savedAddressAt([address('none', null, null)], arish), isNull);
  });

  test('a correction is keyed by a cell about a hundred metres across', () {
    expect(
      addressCell(arish),
      addressCell(const LocationFix(latitude: 31.13161, longitude: 33.80329)),
      reason: 'a phone landing a few metres off is the same spot',
    );
    expect(
      addressCell(arish),
      isNot(addressCell(const LocationFix(latitude: 31.14, longitude: 33.8033))),
      reason: 'the next street is not the same spot',
    );
  });
}
