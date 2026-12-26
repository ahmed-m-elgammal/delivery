// The cart refresh must not overwrite what the customer did while it was
// reading the menu.
//
// refresh() used to snapshot the cart, await one menu read per vendor, and write
// that snapshot back, so a removal, an add, a quantity change or a clear during
// the window was undone - and on the persistent cart the resurrected line was
// written to the device. Each test here performs the action inside the read and
// asserts it survived.
//
// The products are built here on purpose: the fixture falafel is sold out, so a
// refresh drops it for a right-looking reason and a test written against it
// passes for the wrong one.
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

const _shawarma = Product(
  id: 'p1',
  nameEn: 'Shawarma',
  nameAr: 'شاورما',
  sectionId: 's1',
  pricePiasters: 9500,
  descriptionEn: '',
  descriptionAr: '',
);

const _falafel = Product(
  id: 'p2',
  nameEn: 'Falafel',
  nameAr: 'طعمية',
  sectionId: 's1',
  pricePiasters: 5000,
  descriptionEn: '',
  descriptionAr: '',
);

/// A menu whose read the test releases by hand, so a customer action can land
/// in the middle of a refresh.
class _GatedMenu implements CatalogRepository {
  final _gate = Completer<void>();
  int fetches = 0;

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) => throw UnimplementedError();

  @override
  Future<List<Vendor>> fetchVendorsForMap({double? nearLat, double? nearLon}) =>
      throw UnimplementedError();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    fetches++;
    await _gate.future;
    return VendorPageData(
      vendor: _vendor,
      addressEn: '',
      addressAr: '',
      phones: const [],
      sections: const [],
      products: const [_shawarma, _falafel],
    );
  }
}

InMemoryCartRepository _twoLines() => InMemoryCartRepository(
  seed: [
    CartVendorPart(
      vendor: _vendor,
      lines: const [
        CartLine(product: _shawarma, quantity: 1),
        CartLine(product: _falafel, quantity: 1),
      ],
    ),
  ],
);

List<String> _ids(InMemoryCartRepository cart) => [
  for (final part in cart.parts.value)
    for (final line in part.lines) '${line.product.id}x${line.quantity}',
];

void main() {
  extraCases();
  persistenceProbe();
  test('removing a line during the menu refresh brings it back', () async {
    final cart = _twoLines();
    final menu = _GatedMenu();

    final refresh = cart.refresh(menu); // in flight, blocked on the gate
    await Future<void>.delayed(Duration.zero);
    expect(menu.fetches, 1, reason: 'the refresh must be awaiting the menu');

    // the customer removes the falafel while the read is on the wire
    cart.setQuantity(_vendor.id, _falafel.id, 0);
    expect(_ids(cart), ['p1x1'], reason: 'removed on screen');
    expect(cart.cart.value.itemCount, 1);

    menu.release();
    await refresh;

    expect(_ids(cart), ['p1x1'], reason: 'the removed line must stay removed');
  });

  test('a line added during the menu refresh survives it', () async {
    final cart = InMemoryCartRepository(
      seed: [
        CartVendorPart(
          vendor: _vendor,
          lines: const [CartLine(product: _shawarma, quantity: 1)],
        ),
      ],
    );
    final menu = _GatedMenu();

    final refresh = cart.refresh(menu);
    await Future<void>.delayed(Duration.zero);

    cart.addItem(_vendor, _falafel);
    expect(_ids(cart), ['p1x1', 'p2x1']);

    menu.release();
    await refresh;

    expect(_ids(cart), ['p1x1', 'p2x1'], reason: 'the added line must survive');
  });

  test('a quantity bump during the menu refresh sticks', () async {
    final cart = InMemoryCartRepository(
      seed: [
        CartVendorPart(
          vendor: _vendor,
          lines: const [CartLine(product: _shawarma, quantity: 1)],
        ),
      ],
    );
    final menu = _GatedMenu();

    final refresh = cart.refresh(menu);
    await Future<void>.delayed(Duration.zero);

    cart.setQuantity(_vendor.id, _shawarma.id, 3);

    menu.release();
    await refresh;

    expect(_ids(cart), ['p1x3'], reason: 'the stepper bump must survive');
  });

  test('clearing the cart during the menu refresh empties it', () async {
    final cart = _twoLines();
    final menu = _GatedMenu();

    final refresh = cart.refresh(menu);
    await Future<void>.delayed(Duration.zero);

    cart.clear();
    expect(_ids(cart), isEmpty);

    menu.release();
    await refresh;

    expect(_ids(cart), isEmpty, reason: 'a cleared cart must stay clear');
  });
}

/// A store that keeps the last JSON written, to see what the device keeps.
class _MemoryStore implements CartStore {
  String? written;

  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String? json) async => written = json;
}

void persistenceProbe() {
  test('a resurrected line is saved to the device', () async {
    final store = _MemoryStore();
    final cart = PersistentCartRepository(store: store);
    cart.addItem(_vendor, _shawarma);
    cart.addItem(_vendor, _falafel);
    await Future<void>.delayed(Duration.zero);
    expect(store.written, contains('p2'));

    final menu = _GatedMenu();
    final refresh = cart.refresh(menu);
    await Future<void>.delayed(Duration.zero);
    cart.setQuantity(_vendor.id, _falafel.id, 0);
    menu.release();
    await refresh;
    await Future<void>.delayed(Duration.zero);

    expect(store.written, isNot(contains('p2')),
        reason: 'a removed line must not be written back to the device');
  });
}

/// A menu read per vendor that the test releases one at a time, and that can be
/// made to fail, so a multi-vendor cart can be held half-way through.
class _GatedMenus implements CatalogRepository {
  _GatedMenus(this.pages);
  final Map<String, VendorPageData> pages;
  final Map<String, Completer<void>> gates = {};
  final Set<String> failing = {};
  final List<String> fetched = [];

  Completer<void> gate(String vendorId) =>
      gates.putIfAbsent(vendorId, () => Completer<void>());

  void release(String vendorId) {
    if (!gate(vendorId).isCompleted) gate(vendorId).complete();
  }

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) => throw UnimplementedError();

  @override
  Future<List<Vendor>> fetchVendorsForMap({double? nearLat, double? nearLon}) =>
      throw UnimplementedError();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    fetched.add(vendorId);
    await gate(vendorId).future;
    if (failing.contains(vendorId)) throw StateError('offline');
    return pages[vendorId]!;
  }
}

Vendor _vendorNamed(String id) => Vendor(
  id: id,
  nameEn: 'Vendor $id',
  nameAr: 'متجر $id',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: const ['Grills'],
  categoriesAr: const ['مشويات'],
  fleet: DeliveryFleet.marketak,
);

VendorPageData _pageFor(Vendor vendor, Product product) => VendorPageData(
  vendor: vendor,
  addressEn: '',
  addressAr: '',
  phones: const [],
  sections: const [],
  products: [product],
);

void extraCases() {
  test('a vendor whose read failed keeps its lines', () async {
    final first = _vendorNamed('v1');
    final second = _vendorNamed('v2');
    final cart = InMemoryCartRepository(
      seed: [
        CartVendorPart(vendor: first, lines: const [CartLine(product: _shawarma, quantity: 1)]),
        CartVendorPart(vendor: second, lines: const [CartLine(product: _falafel, quantity: 1)]),
      ],
    );
    final menus = _GatedMenus({
      first.id: _pageFor(first, _shawarma),
      second.id: _pageFor(second, _falafel),
    })..failing.add(second.id);

    final refresh = cart.refresh(menus);
    await Future<void>.delayed(Duration.zero);
    menus.release(first.id);
    menus.release(second.id);
    final result = await refresh;

    // a failed read is not a sold-out item: the customer's line stays exactly as
    // they left it, and nothing is reported as dropped
    expect(result.droppedProductIds, isEmpty);
    expect(_ids(cart), ['p1x1', 'p2x1']);
  });

  test('a slow vendor does not disturb the fast ones', () async {
    final first = _vendorNamed('v1');
    final second = _vendorNamed('v2');
    final cart = InMemoryCartRepository(
      seed: [
        CartVendorPart(vendor: first, lines: const [CartLine(product: _shawarma, quantity: 1)]),
        CartVendorPart(vendor: second, lines: const [CartLine(product: _falafel, quantity: 1)]),
      ],
    );
    final menus = _GatedMenus({
      first.id: _pageFor(first, _shawarma),
      second.id: _pageFor(second, _falafel),
    });

    final refresh = cart.refresh(menus);
    await Future<void>.delayed(Duration.zero);
    // both reads are issued before either answers: the fast one lands while the
    // slow one is still open
    expect(menus.fetched.toSet(), {first.id, second.id});
    menus.release(first.id);
    await Future<void>.delayed(Duration.zero);
    // the customer bumps the second vendor's line while its read is still open
    cart.setQuantity(second.id, _falafel.id, 4);
    menus.release(second.id);
    await refresh;

    expect(_ids(cart), ['p1x1', 'p2x4'], reason: 'both lines, with the bump kept');
  });
}
