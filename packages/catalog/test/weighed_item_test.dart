import 'package:catalog/catalog.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

/// A supermarket's weighed item, from the row the menu read returns to the
/// figure the row prints. Before 0367/this change the mapper dropped the item
/// (`if (item['sold_by_weight'] == true) continue;`), so a shop selling rice by
/// the kilo had nothing on its page and nobody could tell why.
void main() {
  Map<String, dynamic> rice() => {
    'id': 'item-rice',
    'category_id': 'cat-1',
    'name': {'ar': 'رز', 'en': 'Rice'},
    'description': {'ar': '', 'en': 'Egyptian rice'},
    'is_available': true,
    'sold_by_weight': true,
    'price_per_kg': 4500,
    'image_key': null,
    'sort_order': 1,
    'item_variants': [
      {'id': 'var-rice', 'label': {}, 'price': 0, 'is_available': true},
    ],
    'weight_options': [
      {'id': 'w-500', 'grams': 500, 'sort_order': 2},
      {'id': 'w-250', 'grams': 250, 'sort_order': 1},
      {'id': 'w-1000', 'grams': 1000, 'sort_order': 3},
    ],
    'item_option_groups': const [],
  };

  Map<String, dynamic> tea() => {
    'id': 'item-tea',
    'category_id': 'cat-1',
    'name': {'ar': 'شاي', 'en': 'Tea'},
    'description': const {},
    'is_available': true,
    'sold_by_weight': false,
    'price_per_kg': null,
    'image_key': null,
    'sort_order': 2,
    'item_variants': [
      {'id': 'var-tea', 'label': {}, 'price': 10000, 'is_available': true},
    ],
    'weight_options': const [],
    'item_option_groups': const [],
  };

  group('a weighed item in the catalog', () {
    test('is shown, not dropped', () {
      final products = CatalogMapper.products([rice()]);
      expect(products, hasLength(1), reason: 'the row sells something');
      expect(products.single.id, 'var-rice');
    });

    test('carries its kilo price and says it is sold by weight', () {
      final product = CatalogMapper.products([rice()]).single;
      expect(product.soldByWeight, isTrue);
      expect(product.pricePerKgPiasters, 4500);
    });

    test('carries the amounts the shop sells, in the shop order', () {
      final product = CatalogMapper.products([rice()]).single;
      expect(
        [for (final option in product.weightOptions) option.grams],
        [250, 500, 1000],
        reason: 'the vendor sorted them 250, 500, 1000',
      );
      expect(product.weightOptions.first.id, 'w-250');
    });

    test('a weighed item whose variant is switched off is sold out', () {
      // the anchor variant is the row a line points at: if the shop switched it
      // off, the item cannot be sold, and a row that says otherwise sends the
      // customer to a refusal at the quote (reviewer fault A4)
      final off = rice();
      (off['item_variants'] as List)[0]['is_available'] = false;
      expect(CatalogMapper.products([off]).single.soldOut, isTrue);
    });

    test('a plain item is unchanged', () {
      final product = CatalogMapper.products([tea()]).single;
      expect(product.soldByWeight, isFalse);
      expect(product.pricePerKgPiasters, isNull);
      expect(product.weightOptions, isEmpty);
      expect(product.pricePiasters, 10000);
    });

    test('a weighed item and a plain one in one menu keep their order', () {
      final products = CatalogMapper.products([rice(), tea()]);
      expect([for (final p in products) p.id], ['var-rice', 'var-tea']);
    });
  });

  group('the amount, written the way both languages read it', () {
    test('a kilo is said as a kilo, not as 1000 g', () {
      final amount = weightAmountFor(1000);
      expect(amount.value, 1);
      expect(amount.isKilograms, isTrue);
    });

    test('grams stay grams', () {
      expect(weightAmountFor(500).value, 500);
      expect(weightAmountFor(500).isKilograms, isFalse);
      expect(weightAmountFor(250).isKilograms, isFalse);
    });

    test('a weight that is not whole kilos stays in grams', () {
      expect(weightAmountFor(1250).value, 1250);
      expect(weightAmountFor(1250).isKilograms, isFalse);
    });
  });
}
