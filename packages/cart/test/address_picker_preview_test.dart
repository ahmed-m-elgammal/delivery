import 'package:cart/cart.dart';
import 'package:cart/src/presentation/widgets/address_picker_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

const _home = CustomerAddress(
  id: 'a1',
  line: '12 El Salam St, Arish',
  phone: '01000000001',
  label: 'Home',
  isDefault: true,
);

const _work = CustomerAddress(
  id: 'a2',
  line: '4 Port Said St, Arish',
  phone: '01000000002',
  label: 'Work',
);

/// The address picker and the checkout after switching, in both languages, at a
/// phone's width. These PNGs are the screenshots sent for review (screen-per-PR
/// rule, Telegram 52201666), so they render real fonts and the real brand theme.
///
/// The Arabic pair is the one that matters: the sheet is a list of addresses in
/// a right-to-left layout, which is where a row can silently reverse.
void main() {
  setUpAll(loadBrandFonts);

  /// The sheet itself, at a phone's height: the checkout lists its addresses in
  /// the address step now, so the sheet's one caller is the home header.
  Future<void> previewSheet(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        debugShowCheckedModeBanner: false,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: Scaffold(
          body: AddressPickerSheet(
            addresses: const [_home, _work],
            selectedId: 'a1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('address picker English', (tester) async {
    await previewSheet(tester, const Locale('en'), 'address_picker_en');
  });

  testWidgets('address picker Arabic', (tester) async {
    await previewSheet(tester, const Locale('ar'), 'address_picker_ar');
  });
}
