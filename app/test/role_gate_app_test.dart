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
  Future<bool?> isOnline() async => false;

  @override
  Future<bool> setOnline({required bool online}) async => online;

  @override
  Future<DateTime> requestDeletion() async => DateTime.now();

  @override
  Future<RiderSupport> loadSupport() async => const RiderSupport();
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

/// The customer home draws the brand twice from Image.asset, the header icon
/// and the home tab mark, so a frame of that home depends on whether those have
/// decoded by the time the frame is taken: cold, the header is missing its
/// icon. Warm both first, or the golden only passes in the test order it was
/// generated in.
Future<void> _warmBrandMark(WidgetTester tester) async {
  final context = tester.element(find.byType(HomeScreen));
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/brand/marketak_icon.png', package: 'shared_ui'),
      context,
    );
    await precacheImage(
      const AssetImage('assets/brand/marketak_mark.png', package: 'shared_ui'),
      context,
    );
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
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
    );
    await _signIn(tester, const Locale('en'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await _warmBrandMark(tester);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/gate_rider_signed_in_en.png'),
    );
  });

  testWidgets('the rider home is one row away in the profile', (tester) async {
    // motion off: the empty-state accent holds its first frame. The 2 s pump
    // below would otherwise capture the Lottie mid-play, and mid-play it is
    // sometimes not on screen at all.
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    useRiderAccess(
      _Access(() async => RiderAccess.approved),
      orders: _NoOrders(),
      account: _Account(),
    );
    await _signIn(tester, const Locale('en'));
    await tester.tap(find.text('Profile'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Rider mode'));
    await tester.pump();
    expect(find.byType(RiderHomeScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    // the empty-state art loads after the home is built: one more frame, or the
    // picture depends on whether the asset happened to arrive in time
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/gate_rider_en.png'),
    );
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
    );
    await _signIn(tester, const Locale('ar'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await _warmBrandMark(tester);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/gate_rider_signed_in_ar.png'),
    );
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
    );
    await _signIn(tester, const Locale('ar'));
    await tester.tap(find.text('حسابي'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('وضع المندوب'));
    await tester.pump();
    expect(find.byType(RiderHomeScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/gate_rider_ar.png'),
    );
  });

  testWidgets('a customer, or a rider whose role is revoked, signs in to the '
      'customer home and never sees the rider screen', (tester) async {
    useRiderAccess(_Access(() async => RiderAccess.notRider));
    await _signIn(tester, const Locale('en'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RiderHomeScreen), findsNothing);
    // past the skeleton, so the frame shows the loaded home
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    await _warmBrandMark(tester);
    await expectLater(
      find.byType(HomeScreen),
      matchesGoldenFile('goldens/gate_customer_en.png'),
    );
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
