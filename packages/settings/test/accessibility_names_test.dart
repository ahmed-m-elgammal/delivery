import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';
import 'package:test_harness/test_harness.dart';

/// What a reader and a keyboard get from the settings screens.
///
/// Two of these are guards rather than fixes: the order-updates switch already
/// names itself from its row, and a label added on top of it made a reader hear
/// the title twice, so the assertion here pins the shape that works. The
/// autofill hints are the change: the fields a customer types their own details
/// into now say what they hold, which is WCAG 1.3.5 and saves the typing too.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1170, 2600);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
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

  testWidgets('the order-updates switch reads its row and stays a switch', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      SettingsScreen(
        repository: InMemorySettingsRepository(languageCode: 'en'),
        onLanguageChanged: (_) {},
        onSignedOut: () {},
        onAccountDeleted: () {},
        onSignIn: () {},
        onOrderHistory: () {},
        onOpenTerms: () {},
        onOpenPrivacy: () {},
        onEditProfile: () async => false,
        embedded: true,
      ),
    );
    final data = tester.getSemantics(find.byType(Switch)).getSemanticsData();
    final label = data.label.trim();
    // the row's title and its hint, once each: the row is a sibling of the
    // switch, and the switch's node is where both land
    expect(label, startsWith('Push notifications'));
    expect(label, contains('Alerts from Marketak on this phone.'));
    expect(
      label.split('Push notifications').length - 1,
      1,
      reason: 'the title must not be announced twice',
    );
    // read the value, not the presence of a flag: a Tristate would satisfy an
    // isNotNull the same way isButton did before it was read properly
    final toggled = data.flagsCollection.isToggled;
    expect(toggled is bool ? toggled : toggled == Tristate.isTrue, isTrue);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    handle.dispose();
  });

  testWidgets('the profile editor fields carry their autofill hints', (
    tester,
  ) async {
    await pump(
      tester,
      ProfileEditScreen(repository: InMemorySettingsRepository()),
    );
    final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields, hasLength(2));
    expect(fields[0].autofillHints, contains(AutofillHints.name));
    expect(fields[1].autofillHints, contains(AutofillHints.telephoneNumber));
  });
}
