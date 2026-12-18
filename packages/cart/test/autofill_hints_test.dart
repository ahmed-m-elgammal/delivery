import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// Autofill hints on the fields a customer types their own details into
/// (WCAG 1.3.5). The hint is invisible, so this reads the field's own widget:
/// what matters is that the phone says telephoneNumber, the name says name and
/// the address line says fullStreetAddress, so the keyboard can offer the
/// customer's own details instead of making them type them again.
class _NewCustomer implements OrderPlacement {
  @override
  Future<ProfileStatus> profileStatus() async => const ProfileStatus(
    name: false,
    phone: false,
    address: false,
    complete: false,
  );

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async =>
      const ProfileStatus(
        name: true,
        phone: true,
        address: false,
        complete: false,
      );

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

void main() {
  setUpAll(loadBrandFonts);

  Future<List<TextField>> fields(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1170, 3000);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: home,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return tester.widgetList<TextField>(find.byType(TextField)).toList();
  }

  testWidgets('the address screen hints the address, the phone and the door', (
    tester,
  ) async {
    final all = await fields(
      tester,
      AddressScreen(placement: _NewCustomer(), locationService: _NoFix()),
    );
    final hints = all.map((f) => f.autofillHints ?? const <String>[]).toList();
    expect(hints[0], contains(AutofillHints.fullStreetAddress));
    expect(hints[1], contains(AutofillHints.telephoneNumber));
    // the label, floor, flat, landmark and note are the customer's own words
    // about their door, and the platform has no type for them: a made-up hint
    // is ignored by the OS, so those stay unhinted rather than pretend
    for (final unhinted in hints.skip(2)) {
      expect(unhinted, isEmpty);
    }
  });

  testWidgets('the profile gate hints the name, the phone and the address', (
    tester,
  ) async {
    final all = await fields(
      tester,
      ProfileGateScreen(placement: _NewCustomer(), locationService: _NoFix()),
    );
    final hints = all.map((f) => f.autofillHints ?? const <String>[]).toList();
    expect(hints[0], contains(AutofillHints.name));
    expect(hints[1], contains(AutofillHints.telephoneNumber));
    expect(hints[2], contains(AutofillHints.fullStreetAddress));
  });
}
