import 'package:cart/cart.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// A placement that reports a brand-new customer: no name, no phone, no
/// address. Used to preview the gate as a first order sees it.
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

/// Full-content previews of the profile gate in both languages, on the real
/// brand theme and fonts, so the screen sent to Ali shows what a first-time
/// customer actually sees.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(WidgetTester tester, Locale locale, String name) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: ProfileGateScreen(
          placement: _NewCustomer(),
          locationService: _NoFix(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('profile gate preview English', (tester) async {
    await preview(tester, const Locale('en'), 'profile_gate_en');
  });

  testWidgets('profile gate preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'profile_gate_ar');
  });

  testWidgets('the phone field reads left to right in Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'profile_gate_ar');
    // a phone number is left to right in any language: without this the
    // leading + jumps to the end of the line in the Arabic frame above
    final phone = tester.widgetList<TextField>(find.byType(TextField)).where(
      (field) => field.keyboardType == TextInputType.phone,
    );
    expect(phone, hasLength(1));
    expect(phone.single.textDirection, TextDirection.ltr);
  });
}
