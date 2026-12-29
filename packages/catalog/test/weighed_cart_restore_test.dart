import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// A weighed line must come back from the device at the price of its amount,
/// not at the kilo price (reviewer fault A2).
///
/// The saved row wrote the unit price only when the line had choices, and a
/// weighed line usually has none - so a restart read the price back as null and
/// fell back to the product's own price, which for a weighed item is the price
/// of a kilo. 500 g of rice at 45.00 a kilo read 45.00 in the cart until the
/// quote landed, and stayed wrong offline.
class _MemoryStore implements CartStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String? json) async => value = json;
}

class _Market extends CatalogRepository {
  const _Market();

  static const vendor = FakeCatalogRepository.fixtureVendor;

  static const rice = Product(
    id: 'rice-v',
    nameEn: 'Rice',
    nameAr: 'رز',
    sectionId: 'grains',
    // the kilo price, which is what a weighed row prints
    pricePiasters: 4500,
    descriptionEn: '',
    descriptionAr: '',
    soldByWeight: true,
    pricePerKgPiasters: 4500,
    weightOptions: [WeightOption(id: 'w-500', grams: 500)],
  );

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) async =>
      throw UnimplementedError('the cart only reads a vendor page');

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async =>
      const VendorPageData(
        vendor: vendor,
        addressEn: '',
        addressAr: '',
        sections: [],
        products: [rice],
      );
}

void main() {
  const catalog = _Market();

  test('a weighed line comes back at its amount price, not the kilo price',
      () async {
    final store = _MemoryStore();
    final first = PersistentCartRepository(store: store)
      ..addItem(
        _Market.vendor,
        _Market.rice,
        // the server's price for 500 g of rice at 45.00 a kilo
        unitPricePiasters: 2250,
        weightOption: const WeightOption(id: 'w-500', grams: 500),
      );
    await Future<void>.delayed(Duration.zero);
    expect(first.cart.value.totalPiasters, 2250);

    final second = PersistentCartRepository(store: store);
    await second.restore(catalog);
    final line = second.parts.value.single.lines.single;
    expect(line.weightOption?.grams, 500);
    expect(line.unitPricePiasters, 2250,
        reason: 'the amount price the server gave, not the kilo price');
    expect(second.cart.value.totalPiasters, 2250);
  });

  test('an amount the shop stopped selling keeps its line and loses only '
      'the amount', () async {
    // QA fault 4: the customer put rice in the cart, closed the app, and the
    // shop stopped selling 500 g. Dropping the line deletes their choice
    // without a word - the one thing they cannot act on. The line stays, with
    // no amount, so the quote can refuse it and say which amount to pick.
    final store = _MemoryStore();
    final first = PersistentCartRepository(store: store)
      ..addItem(
        _Market.vendor,
        _Market.rice,
        unitPricePiasters: 2250,
        weightOption: const WeightOption(id: 'w-500', grams: 500),
      );
    await Future<void>.delayed(Duration.zero);
    expect(first.parts.value.single.lines, hasLength(1));

    final second = PersistentCartRepository(store: store);
    await second.restore(const _OnlyKilo());

    final lines = second.parts.value.single.lines;
    expect(lines, hasLength(1), reason: 'the line is not dropped in silence');
    expect(lines.single.product.id, 'rice-v');
    expect(lines.single.weightOption, isNull, reason: '500 g is gone');
    // nothing is priced on a line with no amount: the kilo price must not
    // stand in for it, which is the A2 shape in a third place
    expect(lines.single.unitPricePiasters, 0,
        reason: 'no amount, no price - not the kilo price');
  });
}

/// The same shop after it stopped selling 500 g: only a whole kilo now.
class _OnlyKilo extends CatalogRepository {
  const _OnlyKilo();

  static const rice = Product(
    id: 'rice-v',
    nameEn: 'Rice',
    nameAr: 'رز',
    sectionId: 'grains',
    pricePiasters: 4500,
    descriptionEn: '',
    descriptionAr: '',
    soldByWeight: true,
    pricePerKgPiasters: 4500,
    weightOptions: [WeightOption(id: 'w-1000', grams: 1000)],
  );

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) async =>
      throw UnimplementedError('the cart only reads a vendor page');

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async =>
      const VendorPageData(
        vendor: FakeCatalogRepository.fixtureVendor,
        addressEn: '',
        addressAr: '',
        sections: [],
        products: [rice],
      );
}
