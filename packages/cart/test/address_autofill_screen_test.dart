import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// What the customer sees when the lookup runs: the street in the field, the
/// label left alone, and - when the town is all that was found - one line under
/// the field saying so, in both languages.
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

class _Geocoder implements ReverseGeocoder {
  _Geocoder(this.place);

  final GeocodedPlace? place;

  @override
  Future<GeocodedPlace?> at(LocationFix point) async => place;
}

class _Corrections implements AddressCorrections {
  @override
  Future<String?> lineAt(LocationFix point) async => null;

  @override
  Future<void> remember(LocationFix point, String line) async {}
}

void main() {
  setUpAll(loadBrandFonts);

  Future<void> pumpAddress(WidgetTester tester, Locale locale, GeocodedPlace? place) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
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
            geocoder: _Geocoder(place),
            corrections: _Corrections(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(
        locale.languageCode == 'ar'
            ? 'استخدم موقعي الحالي'
            : 'Use my current location',
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the street fills the field and the label stays empty', (tester) async {
    await pumpAddress(
      tester,
      const Locale('en'),
      const GeocodedPlace(road: 'شارع الساحه', area: 'الساحة'),
    );

    expect(find.text('شارع الساحه'), findsOneWidget);
    expect(find.text('الساحة'), findsNothing, reason: 'the label is not a district');
    expect(find.text('Only the city was found at this spot. Type the street name.'), findsNothing);
  });

  testWidgets('a city and no street says so under the field', (tester) async {
    await pumpAddress(tester, const Locale('en'), const GeocodedPlace(city: 'Arish'));

    expect(find.text('Only the city was found at this spot. Type the street name.'), findsOneWidget);
  });

  testWidgets('the same line is said in Arabic', (tester) async {
    await pumpAddress(tester, const Locale('ar'), const GeocodedPlace(city: 'Arish'));

    expect(find.text('لقينا المدينة بس في المكان ده. اكتب اسم الشارع.'), findsOneWidget);
  });
}
