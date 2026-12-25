import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/vendor_kind_cards.dart';
import 'package:core/core.dart';
import 'package:orders/orders_testing.dart';
import 'package:orders/orders.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// Home hero previews (tasks 5.1) for a returning and a new customer,
/// both languages, phone and tablet.
/// These PNGs are the screenshots sent to Ali for review
/// (screen-per-PR rule, Telegram 52201666), so they must render real
/// fonts and the real brand theme.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    // tablet previews pass 2502 px wide (834 logical, Ali 52780749)
    required FakeCustomer customer,
    Size size = const Size(1170, 2532),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    // runAsync so the header mark PNG decodes with real I/O before the
    // capture
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...OrdersLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: HomeScreen(
            repository: FakeCatalogRepository(customer: customer),
            ordersRepository: InMemoryOrdersRepository(),
          ),
        ),
      );
      await precacheImage(
        const AssetImage(
          'assets/brand/marketak_icon.png',
          package: 'shared_ui',
        ),
        tester.element(find.byType(Navigator)),
      );
      // The standard demo has the two vendor kinds. Decode their bundled
      // badges at this view's DPR before capturing the row.
      for (final code in ['restaurant', 'market']) {
        await precacheImage(
          AssetImage('assets/kinds/$code.png', package: 'shared_ui'),
          tester.element(find.byType(Navigator)),
        );
      }
      // fixture repository resolves after AppDuration.medium
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    final strip = find.byType(VendorKindCards);
    final bounds = tester.getRect(strip);
    final first = find
        .descendant(of: strip, matching: find.byType(VendorKindBadge))
        .first;
    final image = tester.getRect(first);
    final rtl = locale.languageCode == 'ar';
    // the badge holds the card's leading edge in either direction
    final card = tester.getRect(
      find.descendant(of: strip, matching: find.byType(AppCard)).first,
    );
    final leading = rtl ? image.right > card.center.dx : image.left < card.center.dx;
    expect(leading, isTrue);
    expect(
      find.descendant(of: strip, matching: find.byType(AppCard)),
      findsNWidgets(2),
    );
    final l10n = CatalogLocalizations.of(tester.element(strip));
    for (final subtitle in [
      l10n.kindRestaurantsSubtitle,
      l10n.kindMarketSubtitle,
    ]) {
      expect(
        find.descendant(of: strip, matching: find.text(subtitle)),
        findsOneWidget,
      );
    }
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  const tablet = Size(2502, 2532);

  for (final (customer, tag) in [
    (FakeCustomer.returning, 'returning'),
    (FakeCustomer.newcomer, 'newcomer'),
  ]) {
    for (final lang in ['en', 'ar']) {
      testWidgets('home hero $tag $lang', (tester) async {
        await preview(
          tester,
          Locale(lang),
          'home_hero_${tag}_$lang',
          customer: customer,
        );
      });
      testWidgets('home hero $tag $lang tablet', (tester) async {
        await preview(
          tester,
          Locale(lang),
          'home_hero_${tag}_tablet_$lang',
          customer: customer,
          size: tablet,
        );
      });
    }
  }
}
