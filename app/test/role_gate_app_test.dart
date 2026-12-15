import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/rider/rider_wiring.dart';
import 'package:mobile/main.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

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

/// Signs in with Google on the demo gateway and lets the gate answer.
Future<void> _signIn(WidgetTester tester, Locale locale) async {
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

void main() {
  setUpAll(loadBrandFonts);
  tearDown(() => useRiderAccess(null));

  testWidgets('an approved rider signs in to the customer home', (tester) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    useRiderAccess(
      _Access(() async => RiderAccess.approved),
      orders: _NoOrders(),
      account: _Account(),
      shifts: _Shifts(),
    );
    await _signIn(tester, const Locale('en'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
  });

  testWidgets('the rider home is one row away in the profile', (tester) async {
    // motion off: the empty-state accent holds its first frame, so the rider
    // home is on screen by the time the tap settles.
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    useRiderAccess(
      _Access(() async => RiderAccess.approved),
      orders: _NoOrders(),
      account: _Account(),
      shifts: _Shifts(),
    );
    await _signIn(tester, const Locale('en'));
    await tester.tap(find.text('Profile'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Rider mode'));
    await tester.pump();
    expect(find.byType(RiderHomeScreen), findsOneWidget);
  });

  testWidgets('the rider lands on the customer home in Arabic too', (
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
    await _signIn(tester, const Locale('ar'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
  });

  testWidgets('the rider home in Arabic, one row away in the profile', (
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
    await _signIn(tester, const Locale('ar'));
    await tester.tap(find.text('حسابي'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('وضع المندوب'));
    await tester.pump();
    expect(find.byType(RiderHomeScreen), findsOneWidget);
  });

  testWidgets('a customer, or a rider whose role is revoked, signs in to the '
      'customer home and never sees the rider screen', (tester) async {
    useRiderAccess(_Access(() async => RiderAccess.notRider));
    await _signIn(tester, const Locale('en'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
  });

  testWidgets('a role check that fails signs in to the customer home', (
    tester,
  ) async {
    useRiderAccess(_Access(() async => throw Exception('offline')));
    await _signIn(tester, const Locale('en'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
  });

  testWidgets('a demo build with no role source signs in to the customer '
      'home', (tester) async {
    await _signIn(tester, const Locale('en'));
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
