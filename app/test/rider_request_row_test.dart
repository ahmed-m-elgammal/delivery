import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/rider/rider_request_row.dart';
import 'package:mobile/features/rider/rider_wiring.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';
import 'package:test_harness/test_harness.dart';

class _Requests implements RiderRequestRepository {
  _Requests({this.state = RiderRequestState.none, this.phone = '01000000001'});

  RiderRequestState state;
  String? phone;
  int asks = 0;

  @override
  Future<RiderRequestSnapshot> read() async =>
      RiderRequestSnapshot(state: state, phone: phone);

  @override
  Future<RiderRequestState> request() async {
    asks++;
    return state = RiderRequestState.requested;
  }

  @override
  Future<void> cancel({required String generation}) async =>
      state = RiderRequestState.none;

  @override
  Future<RiderRequestState> readRole() async => state;
}

/// The row in the customer's Account section that asks to become a rider: who
/// sees it, what its line says for each state, and where it leads.
void main() {
  setUpAll(loadBrandFonts);
  tearDown(() {
    riderApproved.value = false;
    useRiderAccess(null);
  });

  Future<void> pump(
    WidgetTester tester,
    Locale locale, {
    bool approved = false,
    RiderRequestRepository? requests,
  }) async {
    tester.view.physicalSize = const Size(1170, 2200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    riderApproved.value = approved;
    useRiderAccess(null, requests: requests);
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
          extraAccountRows: [
            RiderRequestRow(onAddPhone: () async {}),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('a customer who never asked sees the way in', (tester) async {
    await pump(tester, const Locale('en'), requests: _Requests());
    expect(find.text('Deliver with Marketak'), findsOneWidget);
    expect(find.text('Deliver orders in your city'), findsOneWidget);
  });

  testWidgets('the same row in Arabic', (tester) async {
    await pump(tester, const Locale('ar'), requests: _Requests());
    expect(find.text('وصّل مع ماركتك'), findsOneWidget);
    expect(find.text('وصّل طلبات في مدينتك'), findsOneWidget);
  });

  testWidgets('the line says where a request stands', (tester) async {
    await pump(
      tester,
      const Locale('en'),
      requests: _Requests(state: RiderRequestState.requested),
    );
    expect(find.text('Request sent, waiting for review'), findsOneWidget);

    await pump(
      tester,
      const Locale('en'),
      requests: _Requests(state: RiderRequestState.rejected),
    );
    expect(find.text('Not approved this time'), findsOneWidget);

    await pump(
      tester,
      const Locale('en'),
      requests: _Requests(state: RiderRequestState.revoked),
    );
    expect(find.text('Your rider access is off'), findsOneWidget);
  });

  testWidgets('an approved rider sees the rider row instead, never both', (
    tester,
  ) async {
    await pump(
      tester,
      const Locale('en'),
      approved: true,
      requests: _Requests(state: RiderRequestState.approved),
    );
    expect(find.text('Deliver with Marketak'), findsNothing);
  });

  testWidgets('a demo build with no backend draws nothing', (tester) async {
    await pump(tester, const Locale('en'));
    expect(find.text('Deliver with Marketak'), findsNothing);
  });

  testWidgets('tapping it opens the request screen, which can send', (
    tester,
  ) async {
    final requests = _Requests();
    await pump(tester, const Locale('en'), requests: requests);
    await tester.tap(find.text('Deliver with Marketak'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(RiderRequestScreen), findsOneWidget);
    await tester.tap(find.text('Send request'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(requests.asks, 1);
    expect(find.text('Your request is with the team'), findsOneWidget);
  });
}
