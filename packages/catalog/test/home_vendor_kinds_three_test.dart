import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/kind_row.dart';

/// The home kind row with an odd number of kinds: two cards on the first line
/// and one alone on the second, which is the shape a real home will most often
/// have. A line holding one card keeps the two-up width and leaves the empty
/// half on the trailing side, which mirrors with the language, so the Arabic
/// case is asserted rather than assumed.
void main() {
  setUpAll(loadBrandFonts);

  // A line holding one card keeps the two-up width: the lone kind and the odd
  // last line alike. Three kinds used to read as two cards and then one big
  // one, which promotes the card that has least behind it. That is a builder
  // pick of 26 Dec 2026, flagged for Ali and not his decision - he asked for
  // the kind and has not seen this row. The assertion is the half width, so
  // removing the pad fails it.
  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('an odd last line keeps the two-up width (${locale.languageCode})', (
      tester,
    ) async {
      await pumpKindRow(
        tester,
        width: 360,
        locale: locale,
        kinds: const [restaurantKind, marketKind, pharmacyKind],
      );
      final cards = tester.widgetList<AppCard>(find.byType(AppCard)).length;
      expect(cards, 3);
      final half = (360 - 2 * AppSpacing.md - AppSpacing.sm) / 2;
      final first = tester.getRect(find.byType(AppCard).at(0));
      final third = tester.getRect(find.byType(AppCard).at(2));
      expect(third.width, closeTo(half, 1));
      // the same width as the card above it, on the same edge
      expect(third.width, closeTo(first.width, 0.5));
      final rtl = locale.languageCode == 'ar';
      // the card hugs the leading edge and the empty half sits on the
      // trailing one, which mirrors with the language
      expect(
        rtl ? 360 - AppSpacing.md - third.right : third.left - AppSpacing.md,
        closeTo(0, 0.5),
      );
      expect(
        rtl ? third.left : 360 - AppSpacing.md - third.right,
        greaterThan(half),
      );
    });
  }

  for (final locale in [const Locale('en'), const Locale('ar')]) {
    // the shape a real home will most often have: two kinds on the first line
    // and the third alone on the second, in both directions
    testWidgets('golden: three kinds at 360 (${locale.languageCode})', (
      tester,
    ) async {
      await pumpKindRow(
        tester,
        width: 360,
        locale: locale,
        kinds: const [restaurantKind, marketKind, pharmacyKind],
      );
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile(
          'goldens/vendor_kinds_three_${locale.languageCode}.png',
        ),
      );
    });
  }
}
