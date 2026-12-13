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

/// Rendered previews of the Profile tab for Ali's approval (Telegram
/// 123035249): the real HomeScreen shell, the real profileTab wiring, the real
/// brand theme and fonts, at a phone surface, in English and in Arabic, with
/// the delete-account confirm dialog open in one shot.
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

/// The delete-account row label, so the same tap works in both languages.
String deleteLabel(Locale locale) =>
    locale.languageCode == 'ar' ? 'حذف الحساب' : 'Delete account';

void main() {
  setUpAll(loadBrandFonts);

  const phone = Size(1170, 2200);

  Future<void> pumpProfile(
    WidgetTester tester,
    Locale locale, {
    bool guest = false,
  }) async {
    tester.view.physicalSize = phone;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final orders = _PreviewOrders(
      DateTime.now().subtract(const Duration(days: 3)),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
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
          guestLegal: SettingsLegalSection(
            onOpenTerms: () {},
            onOpenPrivacy: () {},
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

  /// The whole shell, bottom navigation included: that is what a person
  /// sees when the Profile tab is open.
  /// The app's one Overlay: the shell plus whatever route is on top of it,
  /// which is what catches the delete dialog in the same kind of shot.
  Future<void> shot(WidgetTester tester, String name) => expectLater(
    find.byType(Overlay).first,
    matchesGoldenFile('goldens/$name.png'),
  );

  Future<void> scrollToBottom(WidgetTester tester) async {
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
  }

  for (final locale in const [Locale('en'), Locale('ar')]) {
    final code = locale.languageCode;
    testWidgets('profile redesign $code top', (tester) async {
      await pumpProfile(tester, locale);
      await shot(tester, 'profile_redesign_${code}_top');
    });

    testWidgets('profile redesign $code bottom', (tester) async {
      await pumpProfile(tester, locale);
      await scrollToBottom(tester);
      await shot(tester, 'profile_redesign_${code}_bottom');
    });

    testWidgets('profile redesign $code delete confirm', (tester) async {
      await pumpProfile(tester, locale);
      await scrollToBottom(tester);
      await tester.ensureVisible(find.text(deleteLabel(locale)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(deleteLabel(locale)));
      await tester.pumpAndSettle();
      await shot(tester, 'profile_redesign_${code}_delete');
    });
  }

  testWidgets('profile redesign guest en', (tester) async {
    await pumpProfile(tester, const Locale('en'), guest: true);
    await shot(tester, 'profile_redesign_guest_en');
  });
}
