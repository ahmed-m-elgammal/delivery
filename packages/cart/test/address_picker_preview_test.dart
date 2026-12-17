import 'package:flutter_test/flutter_test.dart';
import 'package:help/help.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The address picker and the checkout after switching, in both languages, at a
/// phone's width. These PNGs are the screenshots sent for review (screen-per-PR
/// rule, Telegram 52201666), so they render real fonts and the real brand theme.
///
/// The Arabic pair is the one that matters: the sheet is a list of addresses in
/// a right-to-left layout, which is where a row can silently reverse.
class _Book implements AddressBook {
  _Book(this.saved);

  final List<CustomerAddress> saved;

  @override
  Future<List<CustomerAddress>> addresses() async => saved;
}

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

void main() {
  setUpAll(loadBrandFonts);

  Future<void> pumpCheckout(
    WidgetTester tester,
    Locale locale, {
    // a phone's own height for the sheet, taller than a phone for the whole
    // checkout page
    Size size = const Size(1170, 2532),
  }) async {
    await pumpCart(
      tester,
      locale,
      empty: false,
      size: size,
      addressBook: _Book(const [_home, _work]),
      // the dashboard's support number, so the preview shows the footer row
      support: const SupportContacts('+201025846123'),
      onOpenLink: (_) {},
    );
    await tester.pumpAndSettle();
  }

  Future<void> previewSheet(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    await pumpCheckout(tester, locale);
    await tester.tap(
      find.text(locale.languageCode == 'ar' ? 'تغيير' : 'Change'),
    );
    await tester.pumpAndSettle();
    // the whole screen: the sheet sits in the navigator's overlay, over the
    // checkout it was opened from
    await expectLater(
      find.byType(Overlay).first,
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  Future<void> previewSwitched(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    await pumpCheckout(tester, locale, size: const Size(1170, 4200));
    await tester.tap(
      find.text(locale.languageCode == 'ar' ? 'تغيير' : 'Change'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('4 Port Said St, Arish'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('address picker English', (tester) async {
    await previewSheet(tester, const Locale('en'), 'address_picker_en');
  });

  testWidgets('address picker Arabic', (tester) async {
    await previewSheet(tester, const Locale('ar'), 'address_picker_ar');
  });

  testWidgets('checkout after switching English', (tester) async {
    await previewSwitched(
      tester,
      const Locale('en'),
      'cart_address_switched_en',
    );
  });

  testWidgets('checkout after switching Arabic', (tester) async {
    await previewSwitched(
      tester,
      const Locale('ar'),
      'cart_address_switched_ar',
    );
  });
}
