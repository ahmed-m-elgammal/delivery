import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ali, 26 Dec 2026, after a customer read: the same three shops appeared four
/// times, because Popular and New were prefixes of Open now over one vendor
/// list. New vendors is gone; these hold down the other half, that each block
/// drops the shops the blocks above it already showed.
Vendor _vendor(
  String id, {
  int recentOrders = 0,
  VendorStatus status = VendorStatus.open,
  String? offerEn,
  String? offerAr,
  DateTime? offerEndsAt,
}) => Vendor(
  id: id,
  nameEn: id,
  nameAr: id,
  typeEn: '',
  typeAr: '',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 1500,
  status: status,
  hoursLineEn: '',
  hoursLineAr: '',
  categoriesEn: const [],
  categoriesAr: const [],
  fleet: DeliveryFleet.marketak,
  recentOrders: recentOrders,
  offerEn: offerEn,
  offerAr: offerAr,
  offerEndsAt: offerEndsAt,
);

HomeData _home(List<Vendor> vendors) => HomeData(
  addressEn: '',
  addressAr: '',
  cartItemCount: 0,
  activeOrder: null,
  lastOrder: null,
  promos: const [],
  vendors: vendors,
);

void main() {
  test('a shop that is popular and open now is listed once', () {
    final sections = _home([
      _vendor('a', recentOrders: 5),
      _vendor('b', recentOrders: 3),
      _vendor('c'),
    ]).sections;

    expect(sections.popular.map((v) => v.id), ['a', 'b']);
    // c was the only shop left, so Open now is the shop nobody has ordered
    // from yet rather than the same two again
    expect(sections.openNow.map((v) => v.id), ['c']);
    expect(sections.all.map((v) => v.id), ['a', 'b', 'c']);
  });

  test('a shop on offer leads the rail and is not repeated below it', () {
    final end = DateTime.utc(2026, 12, 30);
    final sections = _home([
      _vendor('a', recentOrders: 5, offerEn: '20% off', offerAr: 'خصم 20%', offerEndsAt: end),
      _vendor('b', recentOrders: 3),
      _vendor('c'),
    ]).sections;

    expect(sections.deals.map((v) => v.id), ['a']);
    expect(sections.popular.map((v) => v.id), ['b']);
    expect(sections.openNow.map((v) => v.id), ['c']);
    expect(sections.all.map((v) => v.id), ['a', 'b', 'c']);
  });

  test('no offer anywhere means no rail and the lists are untouched', () {
    final sections = _home([
      _vendor('a', recentOrders: 5),
      _vendor('b', recentOrders: 3),
    ]).sections;

    expect(sections.deals, isEmpty);
    expect(sections.popular.map((v) => v.id), ['a', 'b']);
  });

  test('a half-written offer is not an offer', () {
    final sections = _home([
      _vendor('a', offerEn: '20% off', offerEndsAt: DateTime.utc(2026, 12, 30)),
      _vendor('b', offerEn: '10% off', offerAr: 'خصم 10%'),
    ]).sections;

    expect(sections.deals, isEmpty);
    expect(sections.popular, isEmpty);
    expect(sections.openNow.map((v) => v.id), ['a', 'b']);
  });

  test('a closed shop nobody ordered from is still shown, once', () {
    final sections = _home([
      _vendor('a', recentOrders: 5),
      _vendor('quiet', status: VendorStatus.closed),
    ]).sections;

    expect(sections.popular.map((v) => v.id), ['a']);
    expect(sections.openNow.map((v) => v.id), ['a']);
    expect(sections.closedNow.map((v) => v.id), ['quiet']);
  });

  test('every shop on the page appears exactly once', () {
    final end = DateTime.utc(2026, 12, 30);
    final sections = _home([
      _vendor('a', recentOrders: 9, offerEn: 'free side', offerAr: 'طبق مجاني', offerEndsAt: end),
      _vendor('b', recentOrders: 4),
      _vendor('c', recentOrders: 1),
      _vendor('d'),
      _vendor('e', status: VendorStatus.closed),
    ]).sections;

    final ids = sections.all.map((v) => v.id).toList();
    expect(ids.toSet(), {'a', 'b', 'c', 'd', 'e'});
    expect(ids, hasLength(ids.toSet().length));
  });
}
