import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/profile/profile_wiring.dart';
import 'package:mobile/features/rider/rider_wiring.dart';
import 'package:mobile/main.dart';
import 'package:notifications/notifications.dart';
import 'package:orders/orders.dart';
import 'package:profile/profile.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

class _RiderHomeCache implements HomeCache {
  CachedHome? value;

  @override
  Future<CachedHome?> read() async => value;

  @override
  Future<void> write(HomeData data, DateTime at, {String? addressLine}) async {
    value = CachedHome(data: data, at: at, addressLine: addressLine);
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

class _NoOrders implements RiderOrdersRepository {
  @override
  Future<RiderOrdersSnapshot> load() async =>
      RiderOrdersSnapshot(orders: const [], serverTime: DateTime.now());
}

class _Account implements RiderAccountRepository {
  @override
  Future<RiderProfile> loadProfile() async => const RiderProfile();

  @override
  Future<bool> setOnline({required bool online}) async => online;

  @override
  Future<DateTime> requestDeletion() async => DateTime.now();

  @override
  Future<RiderSupport> loadSupport() async => const RiderSupport();
}

class _Shifts implements RiderShiftRepository {
  @override
  Future<RiderShift> load() async => const RiderShift(
    isOpen: false,
    isOnline: false,
    hasRiderRow: true,
    orders: 0,
    collectedPiasters: 0,
    earnedPiasters: 0,
    netPiasters: 0,
    balancePiasters: 0,
  );

  @override
  Future<RiderShift> start() => load();

  @override
  Future<RiderShift> end() => load();
}

class _Access implements RiderAccessRepository {
  _Access(this._answer);

  final Future<RiderAccess> Function() _answer;

  @override
  Future<RiderAccess> check({bool fresh = false}) => _answer();
}

class _Store implements RiderSideStore {
  _Store([this.saved]);

  RiderSide? saved;
  final writes = <RiderSide>[];

  @override
  Future<RiderSide?> read(String userId) async => saved;

  @override
  Future<void> write(String userId, RiderSide side) async {
    saved = side;
    writes.add(side);
  }
}

/// A rider is a customer on the same phone: both sides, in both directions,
/// with the choice remembered.
void main() {
  setUpAll(loadBrandFonts);
  tearDown(() {
    useRiderAccess(null);
    riderApproved.value = false;
  });

  late _Store store;

  Future<void> side(RiderSide? saved) async {
    store = _Store(saved);
    final choice = RiderSideChoice(store: store, userId: () => 'user-1');
    await choice.load();
    useRiderSide(choice);
  }

  Future<void> signIn(WidgetTester tester, Locale locale) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MarketakApp(locale: locale, theme: brandTestTheme()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byType(FilledButton).first);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(AppDuration.medium);
    await tester.pump();
  }

  testWidgets('an approved rider who chose the customer app opens it', (
    tester,
  ) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    useRiderAccess(
      _Access(() async => RiderAccess.approved),
      orders: _NoOrders(),
      account: _Account(),
      shifts: _Shifts(),
    );
    await side(RiderSide.customer);
    await signIn(tester, const Locale('en'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
  });

  testWidgets('the rider home hands over to the customer app, and remembers '
      'it', (tester) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    useRiderAccess(
      _Access(() async => RiderAccess.approved),
      orders: _NoOrders(),
      account: _Account(),
      shifts: _Shifts(),
    );
    await side(null);
    await signIn(tester, const Locale('en'));
    // a fresh sign-in lands on the customer home: the rider home is behind the
    // row in the profile
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
    await tester.tap(find.text('Profile'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Rider mode'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(RiderHomeScreen), findsOneWidget);

    await tester.tap(find.text('Shop as a customer'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
    expect(store.writes, [RiderSide.rider, RiderSide.customer]);
  });

  testWidgets('a rider side kept on the device does not survive a sign-in', (
    tester,
  ) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    useRiderAccess(
      _Access(() async => RiderAccess.approved),
      orders: _NoOrders(),
      account: _Account(),
      shifts: _Shifts(),
    );
    await side(RiderSide.rider);
    await signIn(tester, const Locale('en'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
    // forgotten, so a restore behind this sign-in cannot land on rider either
    expect(store.saved, RiderSide.customer);
  });

  testWidgets('and the profile row hands back to the rider home', (tester) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    useRiderAccess(
      _Access(() async => RiderAccess.approved),
      orders: _NoOrders(),
      account: _Account(),
      shifts: _Shifts(),
    );
    await side(RiderSide.customer);
    await signIn(tester, const Locale('en'));
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('Profile'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Rider mode'), findsOneWidget);

    await tester.tap(find.text('Rider mode'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(RiderHomeScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(store.writes, [RiderSide.rider]);
  });

  testWidgets('rider sign out clears cached shops and address before login', (
    tester,
  ) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    final data = await tester.runAsync(
      () => const FakeCatalogRepository().fetchHome(),
    );
    final cache = _RiderHomeCache()
      ..value = CachedHome(
        data: data!,
        at: DateTime(2026, 12, 26, 14),
        addressLine: 'El Salam St, Al Arish',
      );
    final settings = settingsRepository(
      configured: false,
      push: null,
      homeCache: cache,
    );
    await side(RiderSide.rider);
    useRiderAccess(_Access(() async => RiderAccess.approved));

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...LocationLocalizations.localizationsDelegates,
          ...NotificationsLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
          ...ProfileLocalizations.localizationsDelegates,
          ...SettingsLocalizations.localizationsDelegates,
          ...RiderLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const [Locale('en')],
        home: afterSignIn(
          false,
          false,
          (_, {required isGuest}) => const SizedBox(),
          settings,
          () {
            expect(
              cache.value,
              isNull,
              reason: 'rider sign out clears the cache before login',
            );
            return const SizedBox(key: ValueKey('rider-signed-out-login'));
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RiderHomeScreen), findsOneWidget);
    expect(cache.value?.data.vendors, isNotEmpty);
    expect(cache.value?.addressLine, 'El Salam St, Al Arish');

    final appBarSignOut = find.descendant(
      of: find.byType(AppAppBar),
      matching: find.text('Sign out'),
    );
    expect(appBarSignOut, findsOneWidget);
    await tester.tap(appBarSignOut);
    await tester.pump();
    await tester.pump();

    expect(cache.value, isNull);
    expect(
      find.byKey(const ValueKey('rider-signed-out-login')),
      findsOneWidget,
    );
  });
}
