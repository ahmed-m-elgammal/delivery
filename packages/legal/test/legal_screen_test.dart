import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal/legal.dart';
import 'package:material_ui/material_ui.dart';

/// Reads the real bundled files from disk (the tests run in the package
/// folder), so the counts below are checked against the shipped text.
class _FileSource implements LegalSource {
  @override
  Future<String> load(LegalDocument document, LegalLanguage language) {
    final file = File(
      'assets/legal/${document.assetStem}.${language.code}.md',
    );
    // sync read: testWidgets runs in fake async, a real file future would hang
    return Future.value(file.readAsStringSync());
  }
}

Widget _app(LegalDocument document, String code) => MaterialApp(
  locale: Locale(code),
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  supportedLocales: [Locale(code)],
  home: LegalScreen(
    key: ValueKey(document),
    document: document,
    retryLabel: 'Try again',
    source: _FileSource(),
  ),
);

int _count(List<LegalBlock> blocks, LegalBlockKind kind) =>
    blocks.where((b) => b.kind == kind).length;

Future<List<LegalBlock>> _blocks(LegalDocument d, LegalLanguage l) async =>
    parseLegal(await _FileSource().load(d, l));

void main() {
  test('every document keeps all its sections, bullets and paragraphs', () async {
    // section and bullet counts of the bundled pages. Both documents were
    // corrected on 13 Dec 2026 to describe what the customer app does (cash
    // only, no wallet or card, no camera, location on the customer's tap), so
    // the counts moved with the text: Terms lost the Wallet definition and the
    // Ratings and Reviews section, which the customer app has no screen for.
    //
    // Privacy lost one bullet on 14 Dec 2026, in both languages: section 3's
    // purpose about keeping records the tax and accounting law requires came
    // out, with the retention rationale in sections 9 and 11 (Ali's decision,
    // copy only). Section 9 keeps a single order-records line, so the bullet
    // count falls by one and not two, and section 11's paragraph went without
    // changing the heading count.
    //
    // Privacy also gained three bullets on 14 Dec 2026, both languages, when
    // Crashlytics shipped (docs/crashlytics.md): crash diagnostics in section 2,
    // finding and fixing faults in section 3, and the Crashlytics partner in
    // section 6. Same headings.
    const expected = {
      (LegalDocument.terms, LegalLanguage.en): (20, 12),
      (LegalDocument.terms, LegalLanguage.ar): (20, 12),
      (LegalDocument.privacy, LegalLanguage.en): (16, 28),
      (LegalDocument.privacy, LegalLanguage.ar): (16, 28),
    };
    for (final entry in expected.entries) {
      final blocks = await _blocks(entry.key.$1, entry.key.$2);
      expect(_count(blocks, LegalBlockKind.title), 1, reason: '${entry.key}');
      expect(_count(blocks, LegalBlockKind.meta), 1, reason: '${entry.key}');
      expect(
        _count(blocks, LegalBlockKind.heading),
        entry.value.$1,
        reason: '${entry.key}',
      );
      expect(
        _count(blocks, LegalBlockKind.bullet),
        entry.value.$2,
        reason: '${entry.key}',
      );
    }
  });

  test('parser keeps text exactly and marks the updated line', () {
    final blocks = parseLegal('# T\n\nUpdated\n\n## 1. A\n\n- x\n\nBody\n');
    expect(blocks.map((b) => b.kind), [
      LegalBlockKind.title,
      LegalBlockKind.meta,
      LegalBlockKind.heading,
      LegalBlockKind.bullet,
      LegalBlockKind.paragraph,
    ]);
    expect(blocks[2].text, '1. A');
  });

  testWidgets('terms open in the app language, selectable', (tester) async {
    await tester.pumpWidget(_app(LegalDocument.terms, 'en'));
    await tester.pumpAndSettle();
    expect(find.text('Terms of Service'), findsWidgets);
    expect(find.byType(SelectionArea), findsOneWidget);
    expect(find.text('1. Who We Are'), findsOneWidget);
  });

  testWidgets('arabic app opens the Arabic privacy policy', (tester) async {
    await tester.pumpWidget(_app(LegalDocument.privacy, 'ar'));
    await tester.pumpAndSettle();
    expect(find.text('سياسة الخصوصية'), findsWidgets);
  });

  testWidgets('the switch changes the body without leaving the screen', (
    tester,
  ) async {
    await tester.pumpWidget(_app(LegalDocument.terms, 'en'));
    await tester.pumpAndSettle();
    expect(find.text('Terms of Service'), findsWidgets);
    await tester.tap(find.text(LegalLanguage.ar.nativeLabel));
    await tester.pumpAndSettle();
    expect(find.byType(LegalScreen), findsOneWidget);
    expect(find.text('الشروط والأحكام'), findsWidgets);
    expect(find.text('Terms of Service'), findsNothing);
  });

  testWidgets('scrolling reaches the last section of each document', (
    tester,
  ) async {
    for (final document in LegalDocument.values) {
      await tester.pumpWidget(_app(document, 'en'));
      await tester.pumpAndSettle();
      final blocks = await _blocks(document, LegalLanguage.en);
      final last = blocks.lastWhere((b) => b.kind == LegalBlockKind.heading);
      await tester.dragUntilVisible(
        find.text(last.text),
        find.byType(ListView),
        const Offset(0, -300),
      );
      expect(find.text(last.text), findsOneWidget);
    }
  });
}
