import 'package:cart/cart.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// A customer who already has a name and phone, so the gate asks only for the
/// address, and whose device gives no location fix.
class _NoFixPlacement implements OrderPlacement {
  @override
  Future<ProfileStatus> profileStatus() async => const ProfileStatus(
    name: true,
    phone: true,
    address: false,
    complete: false,
    nameValue: 'Ali',
    phoneValue: '01000000001',
  );

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async =>
      profileStatus();

  @override
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
  }) async => CustomerAddress(id: 'a1', line: line, phone: phone);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoFix implements LocationService {
  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

/// A typed address with no point is the exception that still saves (0175). The
/// screen has to say what that costs before the customer taps save, instead of
/// holding the button off until a fix arrives (which was the rule before
/// Ali's decision of 15 Dec 2026).
void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a typed address with no location saves and says what it costs', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: ProfileGateScreen(
          placement: _NoFixPlacement(),
          locationService: _NoFix(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // the field says where the point comes from, before the customer types
    expect(find.textContaining('Use my current location'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, '12 Nile street');
    await tester.pumpAndSettle();

    // nothing holds the button off any more: the typed address is enough
    final button = tester.widget<AppButton>(find.byType(AppButton).last);
    expect(button.onPressed, isNotNull);

    // and the cost of saving without a point is said before the tap, not after
    expect(
      find.text(
        "No map point on this address. The rider can't route to your door and "
        'will call you when they arrive.',
      ),
      findsOneWidget,
    );
    expect(find.text('Add your current location to continue.'), findsNothing);
  });
}
