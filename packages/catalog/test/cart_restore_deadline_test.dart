// The cart restoration has a deadline of its own.
//
// restore() reads one menu per vendor, and each of those reads is only bounded
// on its own (the request deadline plus one retry). A cart across three vendors
// on a dead network could therefore hold the first frame for the better part of
// a minute, which is the startup stall #847 reports. The deadline stops the
// restoration where it is and keeps it from writing: a half-read cart must not
// replace the saved one, and nothing may land in the cart after startup has
// moved on.
import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

const _vendor = Vendor(
  id: 'v1',
  nameEn: 'Demo Kitchen',
  nameAr: 'ديمو كيتشن',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: ['Grills'],
  categoriesAr: ['مشويات'],
  fleet: DeliveryFleet.marketak,
);

const _product = Product(
  id: 'p1',
  nameEn: 'Shawarma',
  nameAr: 'شاورما',
  sectionId: 's1',
  pricePiasters: 9500,
  descriptionEn: '',
  descriptionAr: '',
);

/// A menu read that finishes late, the way a stalled network does.
class _SlowMenu implements CatalogRepository {
  _SlowMenu(this.delay);

  final Duration delay;

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    await Future<void>.delayed(delay);
    return const VendorPageData(
      vendor: _vendor,
      addressEn: 'Test street',
      addressAr: 'شارع الاختبار',
      phones: [],
      sections: [
        MenuSection(id: 's1', nameEn: 'Grills', nameAr: 'مشويات'),
      ],
      products: [_product],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A store that remembers whether it was written and with what.
class _RecordingStore implements CartStore {
  _RecordingStore(this.saved);

  final String saved;
  final writes = <String>[];

  @override
  Future<String?> read() async => saved;

  @override
  Future<void> write(String json) async => writes.add(json);

  @override
  Future<void> clear() async {}
}

void main() {
  test('a restoration that runs out of time adds nothing and saves nothing', () async {
    final store = _RecordingStore(
      '{"lines":[{"v":"v1","p":"p1","q":2}]}',
    );
    final cart = PersistentCartRepository(store: store);
    final started = DateTime.now();

    await cart.restore(
      _SlowMenu(const Duration(milliseconds: 200)),
      until: started.add(const Duration(milliseconds: 40)),
    );

    expect(cart.parts.value, isEmpty,
        reason: 'a line read after the deadline must not reach the cart');
    expect(store.writes, isEmpty,
        reason: 'a half-read cart must not replace the saved one');
  });

  test('a restoration inside its deadline still fills the cart', () async {
    final store = _RecordingStore(
      '{"lines":[{"v":"v1","p":"p1","q":2}]}',
    );
    final cart = PersistentCartRepository(store: store);

    await cart.restore(
      _SlowMenu(const Duration(milliseconds: 1)),
      until: DateTime.now().add(const Duration(seconds: 30)),
    );

    expect(cart.parts.value, hasLength(1));
    expect(store.writes, isNotEmpty);
  });
}
