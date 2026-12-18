import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// The line under the field when the lookup named the town and no street.
///
/// It is the ordinary answer in Arish, so it is worth a picture in both
/// languages: the customer has to see that the button did something, and that
/// the street is still theirs to type.
class _Fix implements LocationService {
  @override
  Future<LocationFix?> currentFix() async =>
      const LocationFix(latitude: 31.1316, longitude: 33.8033);

  @override
  Future<LocationFix?> lastKnownFix() async => currentFix();
}

class _Placement implements OrderPlacement {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CityOnly implements ReverseGeocoder {
  @override
  Future<GeocodedPlace?> at(LocationFix point) async =>
      const GeocodedPlace(city: 'Arish');
}

class _Corrections implements AddressCorrections {
  @override
  Future<String?> lineAt(LocationFix point) async => null;

  @override
  Future<void> remember(LocationFix point, String line) async {}
}

void main() {
  setUpAll(loadBrandFonts);
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  for (final lang in ['en', 'ar']) {
    testWidgets('only the city was found, $lang', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CartLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CartLocalizations.supportedLocales,
          home: AddressScreen(
            placement: _Placement(),
            locationService: _Fix(),
            autofill: AddressAutofill(
              geocoder: _CityOnly(),
              corrections: _Corrections(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(lang == 'ar' ? 'استخدم موقعي الحالي' : 'Use my current location'),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(AddressScreen),
        matchesGoldenFile('goldens/address_autofill_city_only_$lang.png'),
      );
    });
  }
}
