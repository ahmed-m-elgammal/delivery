import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_kind_cards.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/kind_row.dart';

void main() {
  setUpAll(loadBrandFonts);

  // The design tester's report: at 360 the title clipped to "Restauran" and
  // the subtitle to "All restaura..."; at 320 to "Restaur". These are the
  // cases that report names, in both languages.
  for (final locale in [const Locale('en'), const Locale('ar')]) {
    for (final width in [320.0, 360.0, 393.0, 600.0]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets(
          'the row holds its words at ${width.toInt()} dp, '
          '${locale.languageCode}, text ${scale}x',
          (tester) async {
            await pumpKindRow(
              tester,
              width: width,
              locale: locale,
              kinds: const [restaurantKind, marketKind],
              textScale: scale,
            );
            expect(tester.takeException(), isNull);
            final l10n = CatalogLocalizations.of(
              tester.element(find.byType(VendorKindCards)),
            );
            for (final label in [
              l10n.kindRestaurants,
              l10n.kindMarket,
              l10n.kindRestaurantsSubtitle,
              l10n.kindMarketSubtitle,
            ]) {
              expect(find.text(label), findsOneWidget, reason: label);
            }
            // at the normal scale a title is one line; once the system text
            // grows it may take a second line, but never a third and never a
            // cut: one word that wrapped would be a broken word
            final maxLines = scale > 1 ? 2 : 1;
            for (final label in [l10n.kindRestaurants, l10n.kindMarket]) {
              final one = lineHeightOf(tester, label);
              final painted = tester.getSize(find.text(label));
              expect(
                painted.height,
                lessThanOrEqualTo(one * scale * maxLines + 0.5),
                reason: '$label fits in $maxLines line(s) at $width',
              );
            }
            // and nothing is cut off at the card's edge
            for (final label in [
              l10n.kindRestaurants,
              l10n.kindMarket,
              l10n.kindRestaurantsSubtitle,
              l10n.kindMarketSubtitle,
            ]) {
              final card = tester.getRect(
                find.ancestor(
                  of: find.text(label),
                  matching: find.byType(AppCard),
                ),
              );
              final text = tester.getRect(find.text(label));
              expect(card.contains(text.topLeft), isTrue, reason: label);
              expect(
                card.contains(text.bottomRight - const Offset(1, 1)),
                isTrue,
                reason: label,
              );
            }
          },
        );
      }
    }
  }

  testWidgets('one kind keeps the two-up width', (tester) async {
    await pumpKindRow(
      tester,
      width: 360,
      locale: const Locale('en'),
      kinds: const [restaurantKind],
    );
    final card = tester.getRect(find.byType(AppCard));
    // half the line, less the gap, the way two cards share it
    expect(card.width, closeTo((360 - 2 * AppSpacing.md - AppSpacing.sm) / 2, 1));
  });

  testWidgets('four kinds make two lines of two', (tester) async {
    await pumpKindRow(
      tester,
      width: 360,
      locale: const Locale('en'),
      kinds: const [restaurantKind, marketKind, pharmacyKind, homeFoodKind],
    );
    expect(tester.takeException(), isNull);
    final first = tester.getRect(find.byType(AppCard).at(0));
    final second = tester.getRect(find.byType(AppCard).at(1));
    final third = tester.getRect(find.byType(AppCard).at(2));
    // two on the first line, side by side, and level
    expect(first.top, second.top);
    expect(first.height, second.height);
    expect(third.top, greaterThan(first.bottom));
  });

  testWidgets('the badge is on the leading edge in both directions', (
    tester,
  ) async {
    for (final locale in [const Locale('en'), const Locale('ar')]) {
      await pumpKindRow(
        tester,
        width: 360,
        locale: locale,
        kinds: const [restaurantKind, marketKind],
      );
      final l10n = CatalogLocalizations.of(
        tester.element(find.byType(VendorKindCards)),
      );
      final badge = tester.getCenter(
        find.byType(VendorKindBadge).first,
      );
      final title = tester.getCenter(find.text(l10n.kindRestaurants));
      expect(
        badge.dx < title.dx,
        locale.languageCode == 'en',
        reason: 'leading edge in ${locale.languageCode}',
      );
    }
  });

  testWidgets('a kind with no badge asset still draws its disc', (tester) async {
    const unknown = VendorKind(
      code: 'pet_store',
      codes: ['pet_store'],
      nameEn: 'Pet store',
      nameAr: 'متجر حيوانات',
    );
    await pumpKindRow(
      tester,
      width: 360,
      locale: const Locale('en'),
      kinds: const [unknown],
      precache: false,
    );
    // the name comes from the kind's own row, with no code change
    expect(find.text('Pet store'), findsOneWidget);
    // and the failed picture left a disc, not a hole
    expect(
      find.descendant(
        of: find.byType(VendorKindBadge),
        matching: find.byType(Container),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a tap reports the kind, and the chosen card shows it', (
    tester,
  ) async {
    final taps = <String>[];
    await pumpKindRow(
      tester,
      width: 360,
      locale: const Locale('en'),
      kinds: const [restaurantKind, marketKind],
      selected: marketKind,
      onTap: (kind) => taps.add(kind.code),
    );
    final l10n = CatalogLocalizations.of(
      tester.element(find.byType(VendorKindCards)),
    );
    await tester.tap(find.text(l10n.kindRestaurants));
    expect(taps, ['restaurant']);
    final chosen = tester.getSemantics(find.text(l10n.kindMarket));
    expect(flag(chosen.flagsCollection.isSelected), isTrue);
  });

  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('golden: the row at 360 (${locale.languageCode})', (
      tester,
    ) async {
      await pumpKindRow(
        tester,
        width: 360,
        locale: locale,
        kinds: const [restaurantKind, marketKind, pharmacyKind, homeFoodKind],
      );
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/vendor_kinds_${locale.languageCode}.png'),
      );
    });
  }
}
