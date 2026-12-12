import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// The cart's re-read now carries what the server charged for each line
/// (quote_cart's `lines`, 0166). A line with choices shows the server's price
/// for exactly those choices, a price that moved is reported, and a line the
/// quote refused leaves the cart. Display only: checkout prices it again.
void main() {
  CartLine lineOf(InMemoryCartRepository cart) =>
      cart.parts.value.single.lines.single;

  InMemoryCartRepository oneConfiguredLine() {
    final cart = InMemoryCartRepository();
    cart.addItem(
      FakeCatalogRepository.fixtureVendor,
      previewShawarma,
      options: const [
        ChosenOption(
          id: 'preview-saj',
          nameEn: 'Saj bread',
          nameAr: 'عيش صاج',
          pricePiasters: 500,
        ),
      ],
      unitPricePiasters: 7500,
    );
    return cart;
  }

  test('the server price for the line replaces the one the cart held', () {
    final cart = oneConfiguredLine();
    final refresh = cart.applyQuotedPrices(const [
      QuotedLinePrice(
        variantId: 'chicken-shawarma-large',
        optionIds: ['preview-saj'],
        unitPricePiasters: 7900,
      ),
    ]);
    // the add-on moved from 500 to 900: the cart shows 7900, not 7500
    expect(lineOf(cart).unitPricePiasters, 7900);
    expect(refresh.priceChanged, isTrue);
    expect(refresh.droppedProductIds, isEmpty);
  });

  test('a quote that agrees with the cart changes nothing', () {
    final cart = oneConfiguredLine();
    final refresh = cart.applyQuotedPrices(const [
      QuotedLinePrice(
        variantId: 'chicken-shawarma-large',
        optionIds: ['preview-saj'],
        unitPricePiasters: 7500,
      ),
    ]);
    // no redraw, and no second quote: the cart already says what the server says
    expect(refresh.changed, isFalse);
    expect(lineOf(cart).unitPricePiasters, 7500);
  });

  test('a line the quote does not price leaves the cart', () {
    final cart = oneConfiguredLine();
    final refresh = cart.applyQuotedPrices(const []);
    // a quote with no lines at all is not a refusal: nothing changes
    expect(refresh.changed, isFalse);
    expect(cart.parts.value, isNotEmpty);

    final refused = cart.applyQuotedPrices(const [
      QuotedLinePrice(
        variantId: 'another-item',
        optionIds: ['preview-saj'],
        unitPricePiasters: 1000,
      ),
    ]);
    expect(refused.droppedProductIds, ['chicken-shawarma-large']);
    expect(cart.parts.value, isEmpty);
  });
}
