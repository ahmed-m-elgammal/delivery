import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// The cart line's identity once one item can be sold with choices (flow 1.4):
/// two selections of one item are two lines, a plain line keeps its old key, and
/// the cart on the device keeps both apart across a restart.
class _MemoryStore implements CartStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String? json) async => value = json;
}

const _cheese = ChosenOption(
  id: 'cheese',
  nameEn: 'Cheese',
  nameAr: 'جبنة',
  pricePiasters: 500,
);
const _garlic = ChosenOption(
  id: 'garlic',
  nameEn: 'Garlic',
  nameAr: 'تومية',
  pricePiasters: 300,
);

Product _plain() => FakeCatalogRepository.fixtureProduct('chicken-shawarma');

/// The live menu as the restore sees it: the fixture vendor, selling the plain
/// shawarma and the one with choices.
class _Menu implements CatalogRepository {
  const _Menu();

  @override
  Future<HomeData> fetchHome() async => throw UnimplementedError();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async => VendorPageData(
    vendor: FakeCatalogRepository.fixtureVendor,
    addressEn: '',
    addressAr: '',
    phone: '',
    sections: const [],
    products: [_plain(), previewShawarma],
  );
}

void main() {
  test('the key is the variant alone when nothing is chosen', () {
    expect(cartLineKey('v1', const []), 'v1');
  });

  test('the key sorts the choices, so the tap order does not make a new line', () {
    expect(
      cartLineKey('v1', const ['garlic', 'cheese']),
      cartLineKey('v1', const ['cheese', 'garlic']),
    );
    expect(cartLineKey('v1', const ['cheese']), isNot(cartLineKey('v1', const [])));
  });

  test('two selections of one item are two lines, each with its own price', () {
    final cart = InMemoryCartRepository();
    final vendor = FakeCatalogRepository.fixtureVendor;
    final product = _plain();
    cart.addItem(
      vendor,
      product,
      options: const [_cheese],
      unitPricePiasters: 7500,
    );
    cart.addItem(
      vendor,
      product,
      options: const [_garlic],
      unitPricePiasters: 7300,
    );
    final lines = cart.parts.value.single.lines;
    expect(lines.length, 2);
    expect(lines.map((l) => l.unitPricePiasters).toList(), [7500, 7300]);
    // the badge counts units, not lines
    expect(cart.cart.value.itemCount, 2);
    expect(cart.cart.value.totalPiasters, 14800);
  });

  test('the same selection twice is one line with two units', () {
    final cart = InMemoryCartRepository();
    final vendor = FakeCatalogRepository.fixtureVendor;
    for (var i = 0; i < 2; i++) {
      cart.addItem(
        vendor,
        _plain(),
        options: const [_cheese],
        unitPricePiasters: 7500,
      );
    }
    final lines = cart.parts.value.single.lines;
    expect(lines.length, 1);
    expect(lines.single.quantity, 2);
  });

  test('a stepper changes the line it belongs to, not the other one', () {
    final cart = InMemoryCartRepository();
    final vendor = FakeCatalogRepository.fixtureVendor;
    cart.addItem(vendor, _plain(), options: const [_cheese], unitPricePiasters: 7500);
    cart.addItem(vendor, _plain(), options: const [_garlic], unitPricePiasters: 7300);
    final target = cart.parts.value.single.lines.first;
    cart.setQuantity(vendor.id, target.key, 3);
    final lines = cart.parts.value.single.lines;
    expect(lines.first.quantity, 3);
    expect(lines.last.quantity, 1);
    // 7500 x 3 + 7300
    expect(cart.cart.value.totalPiasters, 29800);
  });

  test('the choices and the price survive a restart', () async {
    final store = _MemoryStore();
    final catalog = const FakeCatalogRepository();
    final first = PersistentCartRepository(store: store);
    // the item has to offer the choice, or the restore drops the line on
    // purpose (a selection the menu no longer sells)
    first.addItem(
      FakeCatalogRepository.fixtureVendor,
      previewShawarma,
      options: const [
        ChosenOption(
          id: 'preview-cheese',
          nameEn: 'Extra cheese',
          nameAr: 'جبنة زيادة',
          pricePiasters: 700,
        ),
      ],
      unitPricePiasters: 7700,
    );
    // the save is fire-and-forget on a cart change
    await Future<void>.delayed(Duration.zero);

    final second = PersistentCartRepository(store: store);
    await second.restore(const _Menu());
    final line = second.parts.value.single.lines.single;
    expect(line.options.single.id, 'preview-cheese');
    expect(line.unitPricePiasters, 7700);
    expect(line.quantity, 1);
  });

  test('a saved plain line from before options still restores', () async {
    final store = _MemoryStore()
      ..value = '[{"v":"abu-tarek","p":"chicken-shawarma","q":2}]';
    final cart = PersistentCartRepository(store: store);
    await cart.restore(const _Menu());
    final line = cart.parts.value.single.lines.single;
    expect(line.quantity, 2);
    expect(line.options, isEmpty);
    expect(line.unitPricePiasters, _plain().pricePiasters);
  });
}
