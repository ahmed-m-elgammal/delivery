import 'package:catalog/catalog.dart';
import 'package:catalog/l10n/catalog_localizations_ar.dart';
import 'package:catalog/l10n/catalog_localizations_en.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
import 'package:catalog/src/presentation/home_kind_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The home-kitchen plan names the kind `home_kitchen`; the app ships
  // `home_food_made`, whose label and badge are keyed on that code. The mapper
  // is where the two names become one, so a vendor_types row inserted under
  // either code is born as the same kind.
  test('a home_kitchen row becomes the home_food_made kind', () {
    final kinds = CatalogMapper.vendorKinds(
      [
        {'code': 'restaurant', 'name': {'ar': 'مطعم', 'en': 'Restaurant'}},
        {'code': 'home_kitchen', 'name': {'ar': 'مطبخ البيت', 'en': 'Home kitchen'}},
      ],
      [
        Vendor(
          id: 'h',
          nameEn: 'Vh',
          nameAr: 'Vh',
          typeEn: 'Home kitchen',
          typeAr: 'مطبخ البيت',
          typeCode: 'home_kitchen',
          etaMinMinutes: 10,
          etaMaxMinutes: 20,
          deliveryFeePiasters: 2500,
          status: VendorStatus.open,
          hoursLineEn: 'Opens 7:00 AM',
          hoursLineAr: 'يفتح 7:00 ص',
          categoriesEn: const [],
          categoriesAr: const [],
          fleet: DeliveryFleet.marketak,
        ),
      ],
    );
    final home = kinds.single;
    expect(home.code, 'home_food_made');
    expect(home.codes, ['home_kitchen']);
    // and it wears the home-food copy in both languages, not the row's own
    // name and not the neutral fallback
    final ar = CatalogLocalizationsAr();
    final en = CatalogLocalizationsEn();
    expect(HomeKindLabels.label(ar, home, 'ar'), ar.kindHomeFoodMade);
    expect(HomeKindLabels.label(en, home, 'en'), en.kindHomeFoodMade);
    expect(HomeKindLabels.label(ar, home, 'ar'), isNot('مطبخ البيت'));
  });
}
