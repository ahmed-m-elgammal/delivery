import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:cart/src/presentation/order_lines.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// What the cart actually sends when it places an order or asks for a quote
/// (flow 1.4). The server prices the choices, so the wire has to carry which
/// ones, or a configured line arrives as the bare variant.
void main() {
  const cheese = ChosenOption(
    id: 'cheese',
    nameEn: 'Cheese',
    nameAr: 'جبنة',
    pricePiasters: 500,
  );
  const garlic = ChosenOption(
    id: 'garlic',
    nameEn: 'Garlic',
    nameAr: 'تومية',
    pricePiasters: 300,
  );

  CartVendorPart part({List<ChosenOption> options = const []}) =>
      CartVendorPart(
        vendor: FakeCatalogRepository.fixtureVendor,
        lines: [
          CartLine(
            product: FakeCatalogRepository.fixtureProduct('chicken-shawarma'),
            quantity: 2,
            options: options,
            serverUnitPricePiasters: options.isEmpty ? null : 7800,
          ),
        ],
      );

  test('a configured line sends its option ids', () {
    final lines = orderLinesFor([
      part(options: const [cheese, garlic]),
    ]);
    expect(lines.single.toJson(), {
      'variant_id': 'chicken-shawarma',
      'quantity': 2,
      'options': ['cheese', 'garlic'],
    });
  });

  test(
    'a plain line sends no options key at all, so an old server is happy',
    () {
      final lines = orderLinesFor([part()]);
      expect(lines.single.toJson(), {
        'variant_id': 'chicken-shawarma',
        'quantity': 2,
      });
    },
  );

  test('two selections of one variant are two different payloads', () {
    final one = OrderLine(
      variantId: 'v1',
      quantity: 1,
      optionIds: const ['cheese'],
    );
    final other = OrderLine(
      variantId: 'v1',
      quantity: 1,
      optionIds: const ['garlic'],
    );
    expect(one.toJson(), isNot(other.toJson()));
  });
}
