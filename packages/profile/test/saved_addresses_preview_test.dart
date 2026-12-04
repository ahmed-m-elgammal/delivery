import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:profile/profile.dart';
import 'package:profile/profile_testing.dart';
import 'package:test_harness/test_harness.dart';

/// Saved addresses previews, EN and AR.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(WidgetTester tester, Locale locale, String name) async {
    tester.view.physicalSize = const Size(1170, 1600);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...ProfileLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ProfileLocalizations.supportedLocales,
        home: SavedAddressesScreen(repository: InMemoryAddressRepository()),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets(
    'addresses en',
    (t) => preview(t, const Locale('en'), 'addresses_en'),
  );
  testWidgets(
    'addresses ar',
    (t) => preview(t, const Locale('ar'), 'addresses_ar'),
  );
}
