import 'package:cart/cart.dart';
import 'package:location/location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// Two states of the checkout that only exist because of what the customer is
/// told, so they are drawn rather than described: the address step when the
/// saved addresses could not be read (blocked, with the way to try again), and
/// the confirm when he asked the shop for something.
///
/// Both are English and Arabic: the blocked step puts a sentence and a retry
/// where the address list would be, and the note card carries the customer's own
/// words, which are right-to-left text in a left-to-right layout as often as not.
class _Book implements AddressBook {
  @override
  Future<List<CustomerAddress>> addresses() async => const [
    CustomerAddress(
      id: 'a1',
      line: '12 Nile St, Giza',
      phone: '01000000001',
      label: 'Home',
      floor: '3',
      apartment: '7',
      landmark: 'Next to the pharmacy',
    ),
  ];
}

/// A placement that can save an address, so the frame carries the door a real
/// build offers next to the retry instead of a dead end.
class _SavingPlacement implements OrderPlacement {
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
  }) async => CustomerAddress(id: 'a2', line: line, phone: phone);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// No device location: the address form opens with a typed address.
class _NoFix implements LocationService {
  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

/// A read that fails: the state the guard blocks on.
class _BrokenBook implements AddressBook {
  @override
  Future<List<CustomerAddress>> addresses() async {
    throw StateError('the address book is unreachable');
  }
}

void main() {
  setUpAll(loadBrandFonts);

  // 390 x 844 logical points, the phone the frames are reviewed at
  const phone = Size(1170, 2532);

  const note = 'No spicy, extra bread, call me when you arrive';

  Future<void> blocked(WidgetTester tester, Locale locale, String name) async {
    final l10n = await CartLocalizations.delegate.load(locale);
    await pumpCart(
      tester,
      locale,
      empty: false,
      size: phone,
      addressBook: _BrokenBook(),
      placement: _SavingPlacement(),
      locationService: _NoFix(),
    );
    await tester.tap(find.text(l10n.stepContinue).first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  Future<void> confirmNote(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    await pumpCart(
      tester,
      locale,
      empty: false,
      size: phone,
      addressBook: _Book(),
      note: note,
    );
    await walkToPayment(tester, locale);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('address step blocked by a failed read, English', (tester) async {
    await blocked(tester, const Locale('en'), 'checkout_address_blocked_en');
  });

  testWidgets('address step blocked by a failed read, Arabic', (tester) async {
    await blocked(tester, const Locale('ar'), 'checkout_address_blocked_ar');
  });

  testWidgets('confirm with the customer note, English', (tester) async {
    await confirmNote(tester, const Locale('en'), 'checkout_confirm_note_en');
  });

  testWidgets('confirm with the customer note, Arabic', (tester) async {
    await confirmNote(tester, const Locale('ar'), 'checkout_confirm_note_ar');
  });
}
