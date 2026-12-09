import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';
import 'package:test_harness/test_harness.dart';

/// Settings previews, EN and AR, phone and tablet (Ali 52780749).
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name,
    Size size, {
    bool guest = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...SettingsLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: SettingsLocalizations.supportedLocales,
        home: SettingsScreen(
          repository: InMemorySettingsRepository(
            languageCode: locale.languageCode,
            guest: guest,
          ),
          onLanguageChanged: (_) {},
          onSignedOut: () {},
          onAccountDeleted: () {},
          onSignIn: () {},
          onOrderHistory: () {},
          onEditProfile: () async => false,
          embedded: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  const phone = Size(1170, 2200);
  const tablet = Size(2502, 2400);
  testWidgets(
    'settings en',
    (t) => preview(t, const Locale('en'), 'settings_en', phone),
  );
  testWidgets(
    'settings ar',
    (t) => preview(t, const Locale('ar'), 'settings_ar', phone),
  );
  testWidgets(
    'settings tablet en',
    (t) => preview(t, const Locale('en'), 'settings_tablet_en', tablet),
  );
  testWidgets(
    'settings tablet ar',
    (t) => preview(t, const Locale('ar'), 'settings_tablet_ar', tablet),
  );

  testWidgets(
    'settings guest ar',
    (t) =>
        preview(t, const Locale('ar'), 'settings_guest_ar', phone, guest: true),
  );
  testWidgets(
    'settings guest en',
    (t) =>
        preview(t, const Locale('en'), 'settings_guest_en', phone, guest: true),
  );
}
