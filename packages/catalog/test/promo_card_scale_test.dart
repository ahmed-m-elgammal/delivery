import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/home_hero.dart';
import 'package:catalog/src/presentation/widgets/promo_card.dart';
import 'package:catalog/src/presentation/widgets/promo_carousel.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// The home promo card at the text scales a customer can set.
///
/// The card used to sit in a fixed 112-high box that was just enough for one
/// line of the badge, the title and the subtitle at 100%, and too short from
/// 130% up, where the title was clipped and the subtitle disappeared. Nothing
/// caught it because the home goldens were all drawn at 100%.
///
/// These four frames are the guard: 100% is the card as it ships and must stay
/// exactly as it is, and 200% is the state that used to clip. A clipped card
/// throws an overflow in a widget test, so the frames and the test fail
/// together.
void main() {
  setUpAll(loadBrandFonts);

  /// A 360-wide phone, which is the narrowest common Android width and where a
  /// card that grows is most likely to overflow.
  const phone = Size(360, 640);

  Future<void> frame(
    WidgetTester tester,
    Locale locale,
    String name,
    double scale,
  ) async {
    tester.view.physicalSize = phone * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final home = (await tester.runAsync(FakeCatalogRepository().fetchHome))!;
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        debugShowCheckedModeBanner: false,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // two cards, so the pager and its dots are the real ones
                PromoCarousel(promos: home.promos.take(2).toList()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  for (final locale in const [Locale('en'), Locale('ar')]) {
    final lang = locale.languageCode;
    testWidgets('the promo card at 100% text, $lang', (tester) async {
      await frame(tester, locale, 'promo_card_scale100_$lang', 1.0);
    });
    testWidgets('the promo card at 200% text, $lang', (tester) async {
      await frame(tester, locale, 'promo_card_scale200_$lang', 2.0);
    });
  }

  testWidgets('the card grows with the text instead of clipping', (
    tester,
  ) async {
    final home = (await tester.runAsync(FakeCatalogRepository().fetchHome))!;
    Future<Size> cardSize(double scale) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: PromoCarousel(promos: home.promos.take(2).toList()),
            ),
          ),
        ),
      );
      await tester.pump();
      return tester.getSize(find.byType(PromoCard).first);
    }

    final at100 = await cardSize(1.0);
    final at200 = await cardSize(2.0);
    // the box it used to sit in, so the assertion names what changed
    expect(at100.height, lessThanOrEqualTo(AppSize.promoCard));
    expect(
      at200.height,
      greaterThan(at100.height),
      reason: 'the card has to get taller with the text, not clip it',
    );
    // and the pager takes the tallest card's height, so the swipe still works
    expect(
      tester.getSize(find.byType(PageView)).height,
      greaterThanOrEqualTo(at200.height),
    );
  });

  // The newcomer hero wraps the same card, and it had the same fixed height, so
  // it clipped the same way at 200%. It is drawn on its own rather than inside
  // the whole home screen: the home screen has its own 200% overflow elsewhere
  // (a horizontal row in the header), which is a separate finding and would
  // fail this test for a reason that is not the card.
  for (final locale in const [Locale('en'), Locale('ar')]) {
    final lang = locale.languageCode;
    testWidgets('the newcomer hero at 200% text, $lang', (tester) async {
      tester.view.physicalSize = phone * 3;
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final home = (await tester.runAsync(
        FakeCatalogRepository(customer: FakeCustomer.newcomer).fetchHome,
      ))!;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          debugShowCheckedModeBanner: false,
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            // the home page lays the hero out inside its scroll, so the card
            // gets a loose height and sizes to its content. Dropped straight
            // into the body it would stretch to the screen, which is a harness
            // artefact and not what a customer sees
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: HomeHero(data: home),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/promo_hero_scale200_$lang.png'),
      );
    });
  }
}
