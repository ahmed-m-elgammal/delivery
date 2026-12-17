import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:orders/orders_testing.dart';
import 'package:orders/orders.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// Full-content previews of the home screen in both languages (phone
/// width, taller than a phone so the whole scrolled screen is visible).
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
    Size size = const Size(1170, 6900),
  }) async {
    // taller than a phone so the full scrolled home fits one capture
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
            repository: const FakeCatalogRepository(),
            ordersRepository: InMemoryOrdersRepository(),
            onTrackOrder: () {},
            // a build with a map configured: the header then carries the
            // list/map toggle, which is what these previews are here to show
            mapCreditText: '© OpenStreetMap contributors',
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
      // The standard demo has the two vendor groups. Decode their bundled
      // variants at this view's DPR before capturing the row.
      for (final category in [HomeCategory.restaurants, HomeCategory.market]) {
        await precacheImage(
          AssetImage(
            'assets/categories/${category.name}.png',
            package: 'shared_ui',
          ),
          tester.element(find.byType(Navigator)),
        );
      }
      // fixture repository resolves after AppDuration.medium
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('home preview English', (tester) async {
    await preview(tester, const Locale('en'), 'home_en');
  });

  testWidgets('home preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'home_ar');
  });

  Future<void> guestProfilePreview(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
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
            repository: const FakeCatalogRepository(),
            ordersRepository: InMemoryOrdersRepository(),
            isGuest: true,
            onSignIn: () {},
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
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      final profileTab = locale.languageCode == 'ar' ? 'حسابي' : 'Profile';
      await tester.tap(find.text(profileTab));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  // Ali 52467270: the profile tab shows a sign-in prompt for guests.
  testWidgets('profile guest state English', (tester) async {
    await guestProfilePreview(tester, const Locale('en'), 'profile_guest_en');
  });

  testWidgets('profile guest state Arabic', (tester) async {
    await guestProfilePreview(tester, const Locale('ar'), 'profile_guest_ar');
  });

  testWidgets('home preview English tablet', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'home_tablet_en',
      size: const Size(2502, 6000),
    );
  });

  testWidgets('home preview Arabic tablet', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'home_tablet_ar',
      size: const Size(2502, 6000),
    );
  });
}
