import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// A weighed item must not open on an error (QA fault 1).
///
/// The item page asks the server for a price the moment it opens. For a weighed
/// item that request has no amount on it, the server answers
/// weight_amount_required, and the page painted that as "We could not price this
/// just now" with a Try again button - the first thing a customer saw on the
/// rice, in both languages, before touching anything.
///
/// The page has nothing to price until an amount is chosen, so it must not ask.
class _Weighing implements ItemPricing {
  _Weighing();

  final List<String?> asked = [];

  @override
  Future<ItemLinePrice> priceLine({
    required String variantId,
    List<String> optionIds = const [],
    int quantity = 1,
    String? weightOptionId,
  }) async {
    asked.add(weightOptionId);
    if (weightOptionId == null) {
      throw const ItemPriceFailure('price_item_line:weight_amount_required');
    }
    return ItemLinePrice(
      unitPricePiasters: 2250,
      basePricePiasters: 2250,
      optionsTotalPiasters: 0,
      options: const [],
      quantity: quantity,
      lineTotalPiasters: 2250 * quantity,
      orderedGrams: 500 * quantity,
    );
  }
}

const _rice = Product(
  id: 'rice-v',
  nameEn: 'Rice',
  nameAr: 'رز',
  sectionId: 'grains',
  pricePiasters: 4500,
  descriptionEn: '',
  descriptionAr: '',
  soldByWeight: true,
  pricePerKgPiasters: 4500,
  weightOptions: [
    WeightOption(id: 'w-250', grams: 250),
    WeightOption(id: 'w-500', grams: 500),
  ],
);

void main() {
  test('a weighed item opens without asking for a price and without an error',
      () async {
    final pricing = _Weighing();
    final vm = ItemViewModel(
      vendor: FakeCatalogRepository.fixtureVendor,
      product: _rice,
      cartRepository: InMemoryCartRepository(),
      pricing: pricing,
    );
    await Future<void>.delayed(Duration.zero);

    expect(vm.priceFailed, isFalse,
        reason: 'nothing is wrong: no amount has been chosen yet');
    expect(vm.priceErrorCode, isNull);
    expect(vm.price, isNull);
    expect(vm.canAdd, isFalse, reason: 'an amount is still to be chosen');
    expect(pricing.asked, isEmpty,
        reason: 'the page does not ask a question it knows the answer to');

    vm.chooseWeight(_rice.weightOptions[1]);
    await Future<void>.delayed(Duration.zero);

    expect(pricing.asked, ['w-500']);
    expect(vm.priceFailed, isFalse);
    expect(vm.lineTotalPiasters, 2250);
    expect(vm.canAdd, isTrue);
    vm.dispose();
  });

  test('adding a weighed item with no server price never charges the kilo',
      () async {
    // with no pricing seam there is no server figure at all (a preview, an
    // offline build). The kilo price must not stand in for an amount: it is
    // the price of a whole kilo, not of what the customer picked.
    final cart = InMemoryCartRepository();
    final vm = ItemViewModel(
      vendor: FakeCatalogRepository.fixtureVendor,
      product: _rice,
      cartRepository: cart,
    );
    await Future<void>.delayed(Duration.zero);
    vm.chooseWeight(_rice.weightOptions[1]);
    await Future<void>.delayed(Duration.zero);
    expect(vm.canAdd, isTrue);
    vm.addToCart();
    final line = cart.parts.value.single.lines.single;
    expect(line.weightOption?.id, 'w-500');
    expect(line.unitPricePiasters, 0,
        reason: 'no amount price known yet - and never the kilo price');
    vm.dispose();
  });

  test('a weighed item with no amounts cannot be added and says why', () async {
    final pricing = _Weighing();
    final vm = ItemViewModel(
      vendor: FakeCatalogRepository.fixtureVendor,
      product: const Product(
        id: 'rice-v',
        nameEn: 'Rice',
        nameAr: 'رز',
        sectionId: 'grains',
        pricePiasters: 4500,
        descriptionEn: '',
        descriptionAr: '',
        soldByWeight: true,
        pricePerKgPiasters: 4500,
      ),
      cartRepository: InMemoryCartRepository(),
      pricing: pricing,
    );
    await Future<void>.delayed(Duration.zero);
    expect(vm.priceFailed, isFalse);
    expect(vm.product.weightAmountsMissing, isTrue);
    expect(vm.canAdd, isFalse);
    vm.dispose();
  });
}
