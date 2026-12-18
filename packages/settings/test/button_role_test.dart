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

  testWidgets('a row with no tap is not a button', (tester) async {
    final handle = tester.ensureSemantics();
    // the notifications row carries a switch and no onTap, and the rows that
    // open something pass a null tap while the screen is busy
    await pump(tester, const SettingsRow(title: 'Push notifications'));
    expect(isButton(tester, find.text('Push notifications')), isFalse);
    handle.dispose();
  });

  testWidgets('the legal links are links, and keep their words', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      SettingsFooter(onOpenTerms: () {}, onOpenPrivacy: () {}),
    );
    for (final words in const ['Terms of Service', 'Privacy Policy']) {
      final data = tester.getSemantics(find.text(words)).getSemanticsData();
      // they open a document, so a reader hears "link", not "button"
      expect(flag(data.flagsCollection.isLink), isTrue, reason: words);
      expect(flag(data.flagsCollection.isButton), isFalse, reason: words);
      expect(data.hasAction(SemanticsAction.tap), isTrue, reason: words);
    }
    handle.dispose();
  });
}
