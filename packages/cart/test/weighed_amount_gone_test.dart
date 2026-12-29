// A cart line whose amount the shop stopped selling says so.
//
// The line is kept rather than dropped (that is the right call: never change
// the cart under the customer), so it sits there at 0.00 and the quote answers
// "choose how much" - when the truth is that the amount they chose is gone.
// This sentence says the true thing, and the quote's sentence stays for a cart
// where nothing has been chosen yet.
import 'package:cart/cart.dart';
import 'package:cart/l10n/cart_localizations_ar.dart';
import 'package:cart/l10n/cart_localizations_en.dart';
import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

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
  weightOptions: [WeightOption(id: 'w-500', grams: 500)],
);

void main() {
  final en = CartLocalizationsEn();
  final ar = CartLocalizationsAr();

  test('a weighed line with no amount says the amount is gone', () {
    const line = CartLine(product: _rice, quantity: 1);
    expect(
      weightAmountGoneText(en, line),
      'The amount you chose is no longer sold.',
    );
    expect(
      weightAmountGoneText(ar, line),
      'الكمية اللي اخترتها مبقتش معروضة.',
    );
  });

  test('a weighed line that has its amount says nothing', () {
    const line = CartLine(
      product: _rice,
      quantity: 1,
      weightOption: WeightOption(id: 'w-500', grams: 500),
    );
    expect(weightAmountGoneText(en, line), isNull);
  });

  test('a plain line says nothing', () {
    const tea = Product(
      id: 'tea',
      nameEn: 'Tea',
      nameAr: 'شاي',
      sectionId: 'drinks',
      pricePiasters: 1500,
      descriptionEn: '',
      descriptionAr: '',
    );
    expect(weightAmountGoneText(en, const CartLine(product: tea, quantity: 2)),
        isNull);
  });
}
