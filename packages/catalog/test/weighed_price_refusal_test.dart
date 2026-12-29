// A weighed line that cannot be priced says why, in words.
//
// The server refuses a weighed line for three reasons: no amount chosen, an
// amount the shop does not sell, and an item with no kilo price (0370). The
// page used to answer all three with "We could not price this just now", which
// tells the customer nothing they can act on. QA fault 3.
import 'package:catalog/catalog.dart';
import 'package:catalog/l10n/catalog_localizations_ar.dart';
import 'package:catalog/l10n/catalog_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = CatalogLocalizationsEn();
  final ar = CatalogLocalizationsAr();

  test('each weighed refusal has its own sentence', () {
    expect(
      weightRefusalText(en, 'weight_amount_required'),
      'Choose how much you want first.',
    );
    expect(
      weightRefusalText(en, 'weight_amount_invalid'),
      'This shop does not sell that amount. Pick one of the amounts shown.',
    );
    expect(
      weightRefusalText(en, 'weight_price_missing'),
      'This shop has not set a price for this item yet.',
    );
  });

  test('the Arabic says the same three things', () {
    expect(
      weightRefusalText(ar, 'weight_amount_required'),
      'اختار الكمية الأول.',
    );
    expect(
      weightRefusalText(ar, 'weight_amount_invalid'),
      'المحل مش بيبيع الكمية دي. اختار واحدة من الكميات المعروضة.',
    );
    expect(
      weightRefusalText(ar, 'weight_price_missing'),
      'المحل لسه محطش سعر للصنف ده.',
    );
  });

  test('another refusal keeps the generic sentence', () {
    // an option sold out mid-tap, a network code: nothing weighed about it
    expect(weightRefusalText(en, 'variant_unavailable'), isNull);
    expect(weightRefusalText(en, null), isNull);
  });
}
