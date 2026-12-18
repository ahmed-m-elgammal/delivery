import 'package:auth/auth.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The two legal links at the foot of the sign-in screen, in both languages.
///
/// They are spans inside one paragraph rather than widgets of their own, which
/// is why they were reported as unreachable. They are not: a span with a tap
/// recognizer becomes its own semantics node with a tap action and the link
/// flag, and the paragraph's words around them stay plain text. This asserts
/// that, so a later rewrite of the footer cannot quietly fold them back into
/// one unreadable sentence.
void main() {
  setUpAll(loadBrandFonts);

  /// The span's own node: the footer is one paragraph of rich text, so there is
  /// no widget carrying the link's words, only a semantics node of its own. The
  /// tree is walked rather than a finder used, because a finder can only reach
  /// nodes a widget owns.
  /// The span's own node: the footer is one paragraph of rich text, so there is
  /// no widget carrying the link's words, only a semantics node of its own.
  /// Every paragraph on the screen is asked for its node and its children, since
  /// a finder can only reach nodes a widget owns.
  SemanticsNode? nodeOf(WidgetTester tester, String words) {
    SemanticsNode? found;
    void walk(SemanticsNode node) {
      if (found != null) return;
      if (node.getSemanticsData().label.trim() == words) {
        found = node;
        return;
      }
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    for (final paragraph in find.byType(RichText).evaluate()) {
      final finder = find.byElementPredicate((e) => e == paragraph);
      try {
        walk(tester.getSemantics(finder));
      } on StateError {
        continue;
      }
      if (found != null) break;
    }
    return found;
  }

  for (final (language, terms, privacy) in const [
    ('en', 'Terms of Service', 'Privacy Policy.'),
    ('ar', 'شروط الخدمة', 'سياسة الخصوصية.'),
  ]) {
    testWidgets('the legal links are reachable links $language', (tester) async {
      final handle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...AuthLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AuthLocalizations.supportedLocales,
          home: LoginScreen(
            onContinue: (_, _) {},
            onOpenTerms: (_) {},
            onOpenPrivacy: (_) {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      for (final words in [terms, privacy]) {
        final node = nodeOf(tester, words);
        expect(node, isNotNull, reason: '$words has no node of its own');
        final data = node!.getSemanticsData();
        expect(data.label.trim(), words, reason: words);
        expect(data.hasAction(SemanticsAction.tap), isTrue, reason: words);
        expect(data.flagsCollection.isLink, isTrue, reason: words);
      }
      handle.dispose();
    });
  }

  testWidgets('the links are inert without the callbacks that open them', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...AuthLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AuthLocalizations.supportedLocales,
        home: LoginScreen(onContinue: (_, _) {}),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    // the footer is on the screen, so the two nulls below are about the links
    // being inert and not about a missing footer
    expect(
      find.textContaining('Terms of Service', findRichText: true),
      findsWidgets,
    );
    expect(
      find.textContaining('Privacy Policy', findRichText: true),
      findsWidgets,
    );
    // with nothing to open, the span is plain text: no node of its own
    expect(nodeOf(tester, 'Terms of Service'), isNull);
    expect(nodeOf(tester, 'Privacy Policy.'), isNull);
    handle.dispose();
  });
}
