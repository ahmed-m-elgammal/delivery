import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/rider/rider_mode_row.dart';
import 'package:mobile/features/rider/rider_wiring.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';
import 'package:test_harness/test_harness.dart';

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

/// The rider row in the customer's Account section: who sees it, what it says,
/// and where its value comes from.
void main() {
  setUpAll(loadBrandFonts);
  tearDown(() => riderApproved.value = false);

  late _Store store;

  Future<void> choice(RiderSide? saved) async {
    store = _Store(saved);
    final side = RiderSideChoice(store: store, userId: () => 'user-1');
    await side.load();
    useRiderSide(side);
  }

  Future<void> pump(
    WidgetTester tester,
    Locale locale, {
    required bool approved,
  }) async {
    tester.view.physicalSize = const Size(1170, 2200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    riderApproved.value = approved;
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...SettingsLocalizations.localizationsDelegates,
          ...RiderLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: SettingsLocalizations.supportedLocales,
        home: SettingsScreen(
          repository: InMemorySettingsRepository(
            languageCode: locale.languageCode,
          ),
          embedded: true,
          onLanguageChanged: (_) {},
          onSignedOut: () {},
          onAccountDeleted: () {},
          onOrderHistory: () {},
          onSavedAddresses: () {},
          extraAccountRows: const [RiderModeRow()],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an approved rider sees the way back to the rider app', (
    tester,
  ) async {
    await choice(RiderSide.customer);
    await pump(tester, const Locale('en'), approved: true);
    expect(find.text('Rider mode'), findsOneWidget);
    expect(find.text('Open your rider app'), findsOneWidget);
  });

  testWidgets('a customer never sees it', (tester) async {
    await choice(RiderSide.customer);
    await pump(tester, const Locale('en'), approved: false);
    expect(find.text('Rider mode'), findsNothing);
    expect(find.byType(Switch), findsOneWidget); // notifications only
  });

  testWidgets('tapping it moves to the rider side and keeps the choice on the '
      'device', (tester) async {
    await choice(RiderSide.customer);
    await pump(tester, const Locale('en'), approved: true);
    await tester.tap(find.text('Rider mode'));
    await tester.pumpAndSettle();
    expect(store.writes, [RiderSide.rider]);
    expect(riderSide.value, RiderSide.rider);
  });

  testWidgets('the row in English', (tester) async {
    await choice(RiderSide.customer);
    await pump(tester, const Locale('en'), approved: true);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/rider_mode_row_en.png'),
    );
  });

  testWidgets('the row in Arabic', (tester) async {
    await choice(RiderSide.customer);
    await pump(tester, const Locale('ar'), approved: true);
    expect(find.text('وضع المندوب'), findsOneWidget);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/rider_mode_row_ar.png'),
    );
  });
}
