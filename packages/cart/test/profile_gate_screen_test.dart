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
    required double latitude,
    required double longitude,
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
}

/// The address needs coordinates, so a typed address with no location cannot
/// be saved. The screen has to say that, both under the field and under the
/// disabled button (main, 4 Dec 06:08).
void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a typed address with no location says what is missing', (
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

    // the field says why the location matters, before the customer types
    expect(find.textContaining('Use my current location'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, '12 Nile street');
    await tester.pumpAndSettle();

    // the disabled button explains itself instead of just being grey
    expect(find.text('Add your current location to continue.'), findsOneWidget);

    final button = tester.widget<AppButton>(find.byType(AppButton).last);
    expect(button.onPressed, isNull);
  });
}
