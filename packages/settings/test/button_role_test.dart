import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings/settings.dart';
import 'package:test_harness/test_harness.dart';

/// The settings controls that carried a name but no button role.
///
/// Every row on the settings screen says what it does and opens something, and
/// the legal links read as small text but are 48 px targets. A reader heard the
/// words and nothing else, so the two documents a compliance reader looks for
/// first were the quietest controls on the screen. The assertions read the node
/// the words live in.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...SettingsLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: SettingsLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    );
    await tester.pump();
  }

  bool flag(Object? value) =>
      value is bool ? value : value == Tristate.isTrue;

  bool isButton(WidgetTester tester, Finder finder) {
    final node = tester.getSemantics(finder).getSemanticsData();
    return flag(node.flagsCollection.isButton);
  }

  testWidgets('a settings row is a button and keeps its title', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      SettingsRow(title: 'Order history', onTap: () {}),
    );
    final title = find.text('Order history');
    expect(isButton(tester, title), isTrue);
    expect(
      tester
          .getSemantics(title)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('the legal links are buttons and keep their words', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      SettingsFooter(onOpenTerms: () {}, onOpenPrivacy: () {}),
    );
    expect(isButton(tester, find.text('Terms of Service')), isTrue);
    expect(isButton(tester, find.text('Privacy Policy')), isTrue);
    handle.dispose();
  });
}
