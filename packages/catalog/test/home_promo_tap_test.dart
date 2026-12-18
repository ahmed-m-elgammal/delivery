import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/promo_carousel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// Tapping a home promo (tasks 5.3): a code promo hands its code to the
/// composition root, a vendor promo opens that vendor's page.

/// The card the customer can touch. The carousel lays every card out a second
/// time, invisibly, to learn how tall the row has to be, so a bare find.text
/// matches twice; the pager's copy is the one on screen.
Finder onScreen(String text) => find.descendant(
  of: find.byType(PageView),
  matching: find.text(text),
);

void main() {
  Future<List<String>> pumpHome(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
  }) async {
    final codes = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: HomeScreen(
          repository: const FakeCatalogRepository(),
          ordersRepository: InMemoryOrdersRepository(),
          cartRepository: InMemoryCartRepository(),
          onApplyPromoCode: codes.add,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    return codes;
  }

  testWidgets('a code promo passes its code up and confirms', (tester) async {
    final codes = await pumpHome(tester);
    await tester.tap(onScreen('Code JAYLAK20'));
    await tester.pump();
    expect(codes, ['JAYLAK20']);
    expect(find.textContaining('JAYLAK20 saved'), findsOneWidget);
  });

  testWidgets('a vendor promo opens the vendor page', (tester) async {
    await pumpHome(tester);
    await tester.drag(onScreen('Code JAYLAK20'), const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.tap(onScreen('First order'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byType(VendorScreen), findsOneWidget);
  });

  testWidgets('a promo with no action is not tappable', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PromoCarousel(
            promos: const [
              Promo(
                badgeEn: 'B',
                badgeAr: 'B',
                titleEn: 'No action',
                titleAr: 'No action',
                subtitleEn: 's',
                subtitleAr: 's',
              ),
            ],
            promoTap: (promo) => promo.action == null ? null : () => taps++,
          ),
        ),
      ),
    );
    await tester.tap(onScreen('No action'));
    expect(taps, 0);
  });

  testWidgets('a code promo is not tappable without a handler', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: HomeScreen(
          repository: const FakeCatalogRepository(),
          ordersRepository: InMemoryOrdersRepository(),
          cartRepository: InMemoryCartRepository(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.tap(onScreen('Code JAYLAK20'));
    await tester.pump();
    expect(find.textContaining('saved'), findsNothing);
  });

  // The confirmation is localized: the Arabic build shows the Arabic sentence,
  // not the English one (the two frames that used to guard this are gone).
  testWidgets('the code promo confirms in Arabic', (tester) async {
    final codes = await pumpHome(tester, locale: const Locale('ar'));
    // the Arabic card carries the Arabic title, so the tap goes to the
    // carousel itself rather than an English string
    await tester.tap(find.byType(PageView));
    await tester.pump();
    expect(codes, ['JAYLAK20']);
    final l10n = CatalogLocalizations.of(tester.element(find.byType(HomeScreen)));
    expect(find.text(l10n.promoCodeSaved('JAYLAK20')), findsOneWidget);
  });
}
