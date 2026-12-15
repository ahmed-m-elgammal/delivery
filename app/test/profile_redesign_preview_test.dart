import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/profile/last_order_date.dart';
import 'package:mobile/features/profile/profile_wiring.dart';
import 'package:orders/orders.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';
import 'package:test_harness/test_harness.dart';

/// The version the previews draw. Pinned, not the real app version, so a
/// release that raises the build number does not invalidate every golden that
/// shows the footer.
const _previewVersion = '1.0.0';

/// Rendered previews of the Profile tab for Ali's approval (Telegram
/// 123035249 and 123313493): the real HomeScreen shell, the real profileTab
/// wiring, the real brand theme and fonts, at a phone surface, in English and
/// in Arabic.
///
/// The only fixture is the data: the demo settings repository and an orders
/// fake whose newest past order is three days old, which is what the Order
/// history subtitle reads. Nothing here is a mockup.
class _PreviewOrders implements OrdersRepository {
  _PreviewOrders(this.lastOrderOn);

  final DateTime lastOrderOn;

  @override
  ValueListenable<int> get revision => ValueNotifier<int>(0);

  @override
  Future<OrdersData> fetchOrders() async => OrdersData(
    activeOrder: null,
    pastOrders: [
      PastOrderSummary(
        vendorNameEn: 'Abu Tarek Restaurant',
        vendorNameAr: 'مطعم أبو طارق',
        date: lastOrderOn,
        itemCount: 2,
        totalPiasters: 9500,
      ),
    ],
  );

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async =>
      const ActiveOrderSummary(
        displayId: '1043',
        statusCode: 'placed',
        vendorCount: 1,
        itemCount: 1,
        payment: PaymentMethod.cashOnDelivery,
      );
}

void main() {
  setUpAll(loadBrandFonts);

  const phone = Size(1170, 2200);

  Future<void> pumpProfile(
    WidgetTester tester,
    Locale locale, {
    bool guest = false,
    Size size = phone,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final orders = _PreviewOrders(
      DateTime.now().subtract(const Duration(days: 3)),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        builder: textScaleBuilder(textScale),
        debugShowCheckedModeBanner: false,
        localizationsDelegates: const [
          ...SettingsLocalizations.localizationsDelegates,
          ...CatalogLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: SettingsLocalizations.supportedLocales,
        home: HomeScreen(
          repository: const FakeCatalogRepository(),
          ordersRepository: orders,
          cartRepository: InMemoryCartRepository.fixture(),
          isGuest: guest,
          onSignIn: () {},
          guestLegal: SettingsFooter(
            onOpenTerms: () {},
            onOpenPrivacy: () {},
            version: _previewVersion,
          ),
          profileTabBuilder: guest
              ? null
              : (openOrders) => LastOrderDate(
                  repository: orders,
                  builder: (lastOrder) => profileTab(
                    repository: InMemorySettingsRepository(),
                    openOrders: openOrders,
                    lastOrder: lastOrder,
                    openAddresses: () {},
                    openProfileEditor: () async => false,
                    openTerms: () {},
                    openPrivacy: () {},
                    onSignedOut: () {},
                    version: _previewVersion,
                  ),
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // the Profile tab: the person icon, so the same tap works in both
    // languages
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
  }

  /// The app's one Overlay: the shell plus whatever route is on top of it,
  /// which is what catches a confirm dialog in the same kind of shot.
  Future<void> shot(WidgetTester tester, String name) => expectLater(
    find.byType(Overlay).first,
    matchesGoldenFile('goldens/$name.png'),
  );

  /// Scrolls the profile list until [finder] is in view and then lifts it a
  /// little off the bottom edge, so the card around it is in the picture.
  Future<void> bringIntoView(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 250);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 120));
    await tester.pumpAndSettle();
  }

  /// One frame tall enough to hold the whole page. The list is asked for its
  /// scroll extent first: if it still scrolls, the frame is cropping the page
  /// and the test fails rather than shipping a cut screen.
  /// The guest Profile tab: the sign-in prompt with the same footer the
  /// signed-in screen ends with, in place of the big Legal card it used to
  /// carry.
  for (final locale in const [Locale('en'), Locale('ar')]) {
    final code = locale.languageCode;
    testWidgets('profile redesign guest $code', (tester) async {
      await pumpProfile(
        tester,
        locale,
        guest: true,
        size: const Size(1170, 2400),
      );
      await shot(tester, 'profile_redesign_guest_$code');
    });
  }

  for (final locale in const [Locale('en'), Locale('ar')]) {
    final code = locale.languageCode;
    testWidgets('profile redesign $code full page', (tester) async {
      await pumpProfile(tester, locale, size: const Size(1170, 3240));
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(
        position.maxScrollExtent,
        0,
        reason: 'the whole page fits in the frame, nothing is cut off',
      );
      await shot(tester, 'profile_redesign_${code}_full');
    });
  }

  // The Arabic Profile tab at 1.3, the largest scale the app promises to
  // hold: rows, subtitles and the version footer at the size a phone set to
  // large type draws them.
  testWidgets('profile redesign Arabic at 1.3 scale', (tester) async {
    await pumpProfile(
      tester,
      const Locale('ar'),
      size: const Size(1170, 4212),
      textScale: 1.3,
    );
    await shot(tester, 'profile_redesign_ar_13');
  });

  for (final locale in const [Locale('en'), Locale('ar')]) {
    final code = locale.languageCode;
    final ar = code == 'ar';
    final notifications = ar ? 'إشعارات الموبايل' : 'Push notifications';
    final signOut = ar ? 'اخرج من الحساب' : 'Sign out';
    final delete = ar ? 'حذف الحساب' : 'Delete account';

    testWidgets('profile redesign $code top', (tester) async {
      await pumpProfile(tester, locale);
      await shot(tester, 'profile_redesign_${code}_top');
    });

    testWidgets('profile redesign $code notifications', (tester) async {
      await pumpProfile(tester, locale);
      await bringIntoView(tester, find.text(notifications));
      await shot(tester, 'profile_redesign_${code}_notifications');
    });

    testWidgets('profile redesign $code sign out confirm', (tester) async {
      await pumpProfile(tester, locale);
      await bringIntoView(tester, find.text(signOut));
      await tester.tap(find.text(signOut));
      await tester.pumpAndSettle();
      await shot(tester, 'profile_redesign_${code}_signout');
    });

    testWidgets('profile redesign $code delete row and confirm', (
      tester,
    ) async {
      await pumpProfile(tester, locale);
      await bringIntoView(tester, find.text(delete));
      await shot(tester, 'profile_redesign_${code}_delete_row');
      await tester.tap(find.text(delete));
      await tester.pumpAndSettle();
      await shot(tester, 'profile_redesign_${code}_delete');
    });
  }
}
