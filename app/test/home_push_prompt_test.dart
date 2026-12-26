import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/customer/home_wiring.dart';
import 'package:mobile/features/profile/profile_wiring.dart';
import 'package:mobile/l10n/app_localizations.dart';
import 'package:notifications/notifications.dart';
import 'package:notifications/notifications_testing.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:profile/profile.dart';
import 'package:profile/profile_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:settings/settings.dart';

/// Test cache lets the sign-out flow verify its clear without a platform plugin.
class _MemoryHomeCache implements HomeCache {
  CachedHome? value;
  bool failClear = false;

  @override
  Future<CachedHome?> read() async => value;

  @override
  Future<void> write(HomeData data, DateTime at, {String? addressLine}) async {
    value = CachedHome(data: data, at: at, addressLine: addressLine);
  }

  @override
  Future<void> clear() async {
    if (failClear) throw StateError('device storage unavailable');
    value = null;
  }
}

/// The Home is where a signed-in customer who browses actually is. Until this
/// host wrapped it, the ask lived only on order tracking and in Settings, so a
/// customer who signed in and never ordered was never asked, no token was ever
/// registered, and the backend had nothing to send to (docs/decisions-log.md:230,
/// corrected 17 Dec 2026).
CustomerHomeWiring _wiring({
  PushService? push,
  HomeCache? homeCache,
  Widget Function()? login,
}) =>
    CustomerHomeWiring(
      catalog: const FakeCatalogRepository(),
      dishSearch: const FakeDishSearchRepository(),
      orders: InMemoryOrdersRepository(),
      cart: InMemoryCartRepository(),
      itemPricing: null,
      settings: settingsRepository(
        configured: false,
        push: null,
        homeCache: homeCache ?? const PrefsHomeCache(),
      ),
      addresses: InMemoryAddressRepository(),
      login: login ?? () => const SizedBox(),
      tracking: () => const SizedBox(),
      promo: const FakePromoRepository(),
      reorderLimits: ReorderLimits.oneVendor,
      onOpenOrder: (_) {},
      push: push,
      homeCache: homeCache ?? const PrefsHomeCache(),
    );

Future<void> _pumpHome(
  WidgetTester tester, {
  required bool isGuest,
  required CustomerHomeWiring wiring,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        ...CatalogLocalizations.localizationsDelegates,
        ...CartLocalizations.localizationsDelegates,
        ...NotificationsLocalizations.localizationsDelegates,
        ...OrdersLocalizations.localizationsDelegates,
        ...LocationLocalizations.localizationsDelegates,
        ...ProfileLocalizations.localizationsDelegates,
        ...SettingsLocalizations.localizationsDelegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => customerHome(context, isGuest: isGuest, w: wiring),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

PushService _service(FakePushGateway gateway, FakeDeviceTokenRegistry registry) =>
    PushService(gateway: gateway, registry: registry, platform: 'android');

void main() {
  testWidgets('a signed-in customer is asked on Home, and Continue registers '
      'the token', (tester) async {
    final gateway = FakePushGateway();
    final registry = FakeDeviceTokenRegistry();

    await _pumpHome(
      tester,
      isGuest: false,
      wiring: _wiring(push: _service(gateway, registry)),
    );

    expect(
      find.text('Order updates'),
      findsOneWidget,
      reason: 'the sheet appears on Home, where a browsing customer is',
    );
    expect(
      gateway.requests,
      0,
      reason: 'the app explains before the system prompt is asked',
    );
    expect(registry.registered, isEmpty);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(gateway.requests, 1, reason: 'one ask, not one per rebuild');
    expect(
      registry.registered,
      ['android:token-1'],
      reason: 'the token the backend needs to send anything at all',
    );
    expect(find.text('Order updates'), findsNothing);
  });

  testWidgets('a refused prompt is final and registers nothing', (
    tester,
  ) async {
    final gateway = FakePushGateway(onRequest: PushPermission.denied);
    final registry = FakeDeviceTokenRegistry();

    await _pumpHome(
      tester,
      isGuest: false,
      wiring: _wiring(push: _service(gateway, registry)),
    );

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(gateway.requests, 1);
    expect(
      registry.registered,
      isEmpty,
      reason: 'a refused prompt must not register a token: that is a push the '
          'backend would send and the phone would drop',
    );
    expect(find.text('Order updates'), findsNothing);
  });

  testWidgets('a guest is not asked: a guest cannot order and has no row for '
      'a token', (tester) async {
    final gateway = FakePushGateway();
    final registry = FakeDeviceTokenRegistry();

    await _pumpHome(
      tester,
      isGuest: true,
      wiring: _wiring(push: _service(gateway, registry)),
    );

    expect(find.text('Order updates'), findsNothing);
    expect(gateway.requests, 0);
    expect(registry.registered, isEmpty);
  });

  testWidgets('sign out clears the offline home cache before login', (
    tester,
  ) async {
    // FakeCatalogRepository resolves after AppDuration.medium. Await it outside
    // the widget test's fake clock, so the seed is ready before pumping the
    // home.
    final data = await tester.runAsync(
      () => const FakeCatalogRepository().fetchHome(),
    );
    final cache = _MemoryHomeCache()
      ..value = CachedHome(
        data: data!,
        at: DateTime(2026, 12, 26, 14),
        addressLine: 'El Salam St, Al Arish',
      );
    await _pumpHome(
      tester,
      isGuest: false,
      wiring: _wiring(
        homeCache: cache,
        login: () {
          expect(
            cache.value,
            isNull,
            reason: 'the cache is cleared before the login route is built',
          );
          return const SizedBox(key: ValueKey('signed-out-login-route'));
        },
      ),
    );
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();

    expect(cache.value, isNull);
  });

  testWidgets('a cache clear failure does not hold the signed-out customer', (
    tester,
  ) async {
    final cache = _MemoryHomeCache()..failClear = true;
    await _pumpHome(
      tester,
      isGuest: false,
      wiring: _wiring(
        homeCache: cache,
        login: () => const SizedBox(key: ValueKey('signed-out-login-route')),
      ),
    );
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('signed-out-login-route')),
      findsOneWidget,
    );
  });

  testWidgets('a build with no push service hosts the home and asks nothing', (
    tester,
  ) async {
    // A demo build has no service to ask with. The host is still in the tree, and
    // its job there is to stay out of the way: no sheet, no button, and the home
    // itself unchanged.
    await _pumpHome(tester, isGuest: false, wiring: _wiring());

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Order updates'), findsNothing);
    expect(find.text('Continue'), findsNothing);
  });
}
