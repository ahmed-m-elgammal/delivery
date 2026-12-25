import 'dart:ui' show Tristate;

import 'package:catalog/catalog.dart';
import 'package:catalog/l10n/catalog_localizations_ar.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
import 'package:catalog/l10n/catalog_localizations_en.dart';
import 'package:catalog/src/presentation/home_kind_labels.dart';
import 'package:catalog/src/presentation/widgets/vendor_kind_cards.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

const _restaurants = VendorKind(
  code: 'restaurant',
  codes: ['restaurant'],
  nameEn: 'Restaurant',
  nameAr: 'مطعم',
);
const _market = VendorKind(
  code: 'market',
  codes: ['market', 'supermarket', 'store'],
  nameEn: 'Market',
  nameAr: 'ماركت',
);
const _pharmacy = VendorKind(
  code: 'pharmacy',
  codes: ['pharmacy'],
  nameEn: 'Pharmacy',
  nameAr: 'صيدلية',
);
const _homeFood = VendorKind(
  code: 'home_food_made',
  codes: ['home_food_made'],
  nameEn: 'Home food made',
  nameAr: 'الأكل البيتي',
);

/// The row on its own, at a given width and text scale, in one language.
Future<void> _pumpRow(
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
        await precacheImage(
          AssetImage('assets/kinds/${kind.code}.png', package: 'shared_ui'),
          context,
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
double _lineHeight(WidgetTester tester, String text) {
  final widget = tester.widget<Text>(find.text(text).first);
  final painter = TextPainter(
    text: TextSpan(text: widget.data, style: widget.style),
    textDirection: TextDirection.ltr,
    textScaler: const TextScaler.linear(1),
  )..layout();
  return painter.preferredLineHeight;
}

void main() {

  // The home-kitchen plan names the kind `home_kitchen`; the app ships
  // `home_food_made`, whose label and badge are keyed on that code. The mapper
  // is where the two names become one, so a vendor_types row inserted under
  // either code is born as the same kind.
  test('a home_kitchen row becomes the home_food_made kind', () {
    final kinds = CatalogMapper.vendorKinds(
      [
        {'code': 'restaurant', 'name': {'ar': 'مطعم', 'en': 'Restaurant'}},
        {'code': 'home_kitchen', 'name': {'ar': 'مطبخ البيت', 'en': 'Home kitchen'}},
      ],
      [
        Vendor(
          id: 'h',
          nameEn: 'Vh',
          nameAr: 'Vh',
          typeEn: 'Home kitchen',
          typeAr: 'مطبخ البيت',
          typeCode: 'home_kitchen',
          etaMinMinutes: 10,
          etaMaxMinutes: 20,
          deliveryFeePiasters: 2500,
          status: VendorStatus.open,
          hoursLineEn: 'Opens 7:00 AM',
          hoursLineAr: 'يفتح 7:00 ص',
          categoriesEn: const [],
          categoriesAr: const [],
          fleet: DeliveryFleet.marketak,
        ),
      ],
    );
    final home = kinds.single;
    expect(home.code, 'home_food_made');
    expect(home.codes, ['home_kitchen']);
    // and it wears the home-food copy in both languages, not the row's own
    // name and not the neutral fallback
    final ar = CatalogLocalizationsAr();
    final en = CatalogLocalizationsEn();
    expect(HomeKindLabels.label(ar, home, 'ar'), ar.kindHomeFoodMade);
    expect(HomeKindLabels.label(en, home, 'en'), en.kindHomeFoodMade);
    expect(HomeKindLabels.label(ar, home, 'ar'), isNot('مطبخ البيت'));
  });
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
            await _pumpRow(
              tester,
              width: width,
              locale: locale,
              kinds: const [_restaurants, _market],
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
              final one = _lineHeight(tester, label);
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
    await _pumpRow(
      tester,
      width: 360,
      locale: const Locale('en'),
      kinds: const [_restaurants],
    );
    final card = tester.getRect(find.byType(AppCard));
    // half the line, less the gap, the way two cards share it
    expect(card.width, closeTo((360 - 2 * AppSpacing.md - AppSpacing.sm) / 2, 1));
  });

  testWidgets('an odd kind on the last line takes the whole line', (
    tester,
  ) async {
    await _pumpRow(
      tester,
      width: 360,
      locale: const Locale('en'),
      kinds: const [_restaurants, _market, _pharmacy],
    );
    final cards = tester.widgetList<AppCard>(find.byType(AppCard)).length;
    expect(cards, 3);
    final third = tester.getRect(find.byType(AppCard).at(2));
    expect(third.width, closeTo(360 - 2 * AppSpacing.md, 1));
  });

  testWidgets('four kinds make two lines of two', (tester) async {
    await _pumpRow(
      tester,
      width: 360,
      locale: const Locale('en'),
      kinds: const [_restaurants, _market, _pharmacy, _homeFood],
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
      await _pumpRow(
        tester,
        width: 360,
        locale: locale,
        kinds: const [_restaurants, _market],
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
    await _pumpRow(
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
    await _pumpRow(
      tester,
      width: 360,
      locale: const Locale('en'),
      kinds: const [_restaurants, _market],
      selected: _market,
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

  for (final locale in [const Locale('en'), const Locale('ar')]) {
    testWidgets('golden: the row at 360 (${locale.languageCode})', (
      tester,
    ) async {
      await _pumpRow(
        tester,
        width: 360,
        locale: locale,
        kinds: const [_restaurants, _market, _pharmacy, _homeFood],
      );
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/vendor_kinds_${locale.languageCode}.png'),
      );
    });
  }
}

/// The semantics flag reader the repo's other widget tests use.
bool flag(Object? value) => value is bool ? value : value == Tristate.isTrue;

