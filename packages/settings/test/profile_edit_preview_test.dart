import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';
import 'package:test_harness/test_harness.dart';

/// The profile editor and the Profile tab after it saves, EN and AR at phone
/// width (Ali 52872670).
void main() {
  setUpAll(loadBrandFonts);

  const phone = Size(1170, 2200);

  Future<void> pump(WidgetTester tester, Locale locale, Widget home) async {
    tester.view.physicalSize = phone;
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
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> preview(WidgetTester tester, Locale locale, String name) async {
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  /// The Profile tab as it stands after a save, so the account row shows the
  /// values the server kept.
  Future<Widget> savedTab() async {
    final repository = InMemorySettingsRepository();
    await repository.saveProfile(
      name: 'Ahmed Hassan Mohamed',
      phone: '+20 100 123 4567',
    );
    return SettingsScreen(
      repository: repository,
      embedded: true,
      onLanguageChanged: (_) {},
      onSignedOut: () {},
      onAccountDeleted: () {},
      onEditProfile: () async => false,
    );
  }

  testWidgets('profile editor en', (tester) async {
    await pump(
      tester,
      const Locale('en'),
      ProfileEditScreen(repository: InMemorySettingsRepository()),
    );
    await preview(tester, const Locale('en'), 'profile_edit_en');
  });

  testWidgets('profile editor ar', (tester) async {
    await pump(
      tester,
      const Locale('ar'),
      ProfileEditScreen(repository: InMemorySettingsRepository()),
    );
    await preview(tester, const Locale('ar'), 'profile_edit_ar');
  });

  testWidgets('profile saved en', (tester) async {
    await pump(tester, const Locale('en'), await savedTab());
    await preview(tester, const Locale('en'), 'profile_saved_en');
  });

  testWidgets('profile saved ar', (tester) async {
    await pump(tester, const Locale('ar'), await savedTab());
    await preview(tester, const Locale('ar'), 'profile_saved_ar');
  });
}
