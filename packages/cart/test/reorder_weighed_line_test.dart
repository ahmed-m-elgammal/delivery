// "Order again" has to bring a weighed line back weighed.
//
// The reorder matched a past line to the live menu by variant id and re-added
// it with no amount and no price, because a weighed line never carries
// options. The line came back at the variant's own price - zero for a weighed
// item - or, worse, at product.pricePiasters, which for a weighed item is the
// kilo price. The quote then refused the whole cart with weight_amount_required
// on a cart with no amount picker, so the customer's only way out was deleting
// a line they never knowingly added. Reviewer's fourth site.
import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

const _vendor = Vendor(
  id: 'v1',
  nameEn: 'Market',
  nameAr: 'ماركت',
  typeEn: 'Market',
  typeAr: 'ماركت',
  etaMinMinutes: 15,
  etaMaxMinutes: 25,
  deliveryFeePiasters: 1000,
  status: VendorStatus.open,
  hoursLineEn: 'Open',
  hoursLineAr: 'مفتوح',
  categoriesEn: ['Groceries'],
  categoriesAr: ['بقالة'],
  fleet: DeliveryFleet.marketak,
);

const _rice = Product(
  id: 'rice-v',
  nameEn: 'Rice',
  nameAr: 'رز',
  sectionId: 'grains',
  // a weighed item's own price is the kilo price
  pricePiasters: 4500,
  descriptionEn: '',
  descriptionAr: '',
  soldByWeight: true,
  pricePerKgPiasters: 4500,
  weightOptions: [
    WeightOption(id: 'w-250', grams: 250),
    WeightOption(id: 'w-500', grams: 500),
    WeightOption(id: 'w-1000', grams: 1000),
  ],
);

class _Market implements CatalogRepository {
  const _Market();

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) =>
      throw UnimplementedError('reorder never reads the home');

  @override
  Future<List<Vendor>> fetchVendorsForMap({double? nearLat, double? nearLon}) =>
      throw UnimplementedError('reorder never reads the map');

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async =>
      const VendorPageData(
        vendor: _vendor,
        addressEn: '1 Street',
        addressAr: 'شارع ١',
        sections: [],
        products: [_rice],
      );
}

PastOrderSummary _order(List<ReorderLine> lines) => PastOrderSummary(
  vendorNameEn: 'Market',
  vendorNameAr: 'ماركت',
  date: DateTime(2026, 12, 1),
  itemCount: 1,
  totalPiasters: 2250,
  lines: lines,
);

void main() {
  test('a weighed line comes back with its amount, priced for that amount',
      () async {
    final cart = InMemoryCartRepository();
    final result = await ReorderUseCase(catalog: const _Market(), cart: cart)(
      _order(const [
        ReorderLine(
          vendorId: 'v1',
          variantId: 'rice-v',
          quantity: 1,
          orderedGrams: 500,
          unitPricePiasters: 2250,
        ),
      ]),
    );

    expect(result.added, 1);
    final line = cart.parts.value.single.lines.single;
    // the amount is what makes the line placeable at all: without it the
    // quote answers weight_amount_required and the cart cannot be ordered
    expect(line.weightOption?.id, 'w-500');
    expect(line.unitPricePiasters, 2250,
        reason: 'the amount price, not the kilo price');
    expect(cart.cart.value.totalPiasters, 2250);
  });

  test('a line of two 500 g comes back as two 500 g, not as one kilo', () async {
    // ordered_grams is the amount TIMES the quantity (0369 writes
    // w.grams * l.qty): a 2 x 500 g line carries 1000. Matching that against
    // the amounts on offer finds the 1 kg amount, and re-adding it at quantity
    // 2 charges 2 kg for a kilo - a clean double charge, because the quote
    // prices what the cart holds. The quantity has to be part of the match.
    final cart = InMemoryCartRepository();
    await ReorderUseCase(catalog: const _Market(), cart: cart)(
      _order(const [
        ReorderLine(
          vendorId: 'v1',
          variantId: 'rice-v',
          quantity: 2,
          // order_items.unit_price is per unit: 2250 for 500 g, line_total 4500
          orderedGrams: 1000,
          unitPricePiasters: 2250,
        ),
      ]),
    );

    final line = cart.parts.value.single.lines.single;
    expect(line.weightOption?.grams, 500, reason: 'per unit, not the total');
    expect(line.quantity, 2);
    expect(cart.cart.value.totalPiasters, 4500,
        reason: 'what the customer paid: 2 x 500 g, not 2 x 1 kg');
  });

  test('an amount the shop stopped selling is skipped, not added bare',
      () async {
    final cart = InMemoryCartRepository();
    final result = await ReorderUseCase(catalog: const _Market(), cart: cart)(
      _order(const [
        ReorderLine(
          vendorId: 'v1',
          variantId: 'rice-v',
          quantity: 1,
          orderedGrams: 750,
          unitPricePiasters: 3375,
        ),
      ]),
    );

    expect(result.added, 0);
    expect(result.skipped, 1);
    expect(cart.parts.value, isEmpty,
        reason: 'a weighed line is never added without an amount');
  });
}
