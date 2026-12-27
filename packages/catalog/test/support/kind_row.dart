import 'dart:ui' show Tristate;

import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_kind_cards.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

// The harness the home kind row is tested with: four kinds, a row pumped on its
// own at a given width, text scale and language, and the two readers a test
// needs to turn a picture back into numbers. Two test files use it - the row's
// own tests and the three-kind line's - so neither has to repeat it.

const restaurantKind = VendorKind(
  code: 'restaurant',
  codes: ['restaurant'],
  nameEn: 'Restaurant',
  nameAr: 'مطعم',
);
const marketKind = VendorKind(
  code: 'market',
  codes: ['market', 'supermarket', 'store'],
  nameEn: 'Market',
  nameAr: 'ماركت',
);
const pharmacyKind = VendorKind(
  code: 'pharmacy',
  codes: ['pharmacy'],
  nameEn: 'Pharmacy',
  nameAr: 'صيدلية',
);
const homeFoodKind = VendorKind(
  // the card's code is the mapped one; `codes` are the table's, because that
  // is what covers() compares against a vendor's raw typeCode
  code: 'home_food_made',
  codes: ['home_kitchen'],
  nameEn: 'Home food made',
  nameAr: 'الأكل البيتي',
);

/// The row on its own, at a given width and text scale, in one language.
Future<void> pumpKindRow(
  WidgetTester tester, {
  required double width,
  required Locale locale,
  required List<VendorKind> kinds,
  VendorKind? selected,
  ValueChanged<VendorKind>? onTap,
  double textScale = 1,
  bool precache = true,
}) async {
  tester.view.physicalSize = Size(width * 3, 820 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: brandTestTheme(),
      localizationsDelegates: CatalogLocalizations.localizationsDelegates,
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 820),
          devicePixelRatio: 3,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Directionality(
          textDirection: locale.languageCode == 'ar'
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: VendorKindCards(
                  kinds: kinds,
                  selected: selected,
                  onTap: onTap,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  final context = tester.element(find.byType(VendorKindCards));
  await tester.runAsync(() async {
    if (!precache) return;
    for (final kind in kinds) {
      try {
        await precacheGoldenImages(
          context,
          [AssetImage('assets/kinds/${kind.code}.png', package: 'shared_ui')],
        );
      } on Object {
        // a kind the repo has no badge for: the card draws its disc instead,
        // which is what one of these tests is here to see
      }
    }
  });
  await tester.pump();
  await tester.pump();
}

/// The height of one line of the label, so a wrapped or clipped title is
/// visible as a number rather than as a picture.
double lineHeightOf(WidgetTester tester, String text) {
  final widget = tester.widget<Text>(find.text(text).first);
  final painter = TextPainter(
    text: TextSpan(text: widget.data, style: widget.style),
    textDirection: TextDirection.ltr,
    textScaler: const TextScaler.linear(1),
  )..layout();
  return painter.preferredLineHeight;
}

/// The semantics flag reader the repo's other widget tests use.
bool flag(Object? value) => value is bool ? value : value == Tristate.isTrue;

