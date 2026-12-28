import 'dart:ui' show Locale, Size;

import 'package:cart/cart.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cart_test_pump.dart';

/// A profile that has a name and phone but no address, so the profile gate
/// asks only for the address when it opens.
class _NeedsAddressPlacement implements OrderPlacement {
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

/// A backend that answers, with no address saved: the customer has to add one
/// before the address step can be left.
class _EmptyBook implements AddressBook {
  @override
  Future<List<CustomerAddress>> addresses() async => const [];
}

class _NoFix implements LocationService {
  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

/// A no_address refusal once drew two identical "Add a delivery address"
/// buttons: the address-screen button and the complete-profile gate button
/// both fire on no_address, because the gate covers a missing address too
/// (Ali, 4 Dec, Telegram 59309952). One button stays, and it opens the gate.
void main() {
  testWidgets('a cart with no address cannot leave the address step', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      noAddress: true,
      placement: _NeedsAddressPlacement(),
      locationService: _NoFix(),
      addressBook: _EmptyBook(),
    );

    await tester.tap(find.text(en.stepContinue).first);
    await tester.pumpAndSettle();

    // the reason is drawn above the button, and the button waits for it
    expect(find.text(en.addressNeedOne), findsOneWidget);
    final button = tester.widget<AppButton>(
      find.widgetWithText(AppButton, en.stepContinue),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('the address step offers one way to add an address', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      noAddress: true,
      placement: _NeedsAddressPlacement(),
      locationService: _NoFix(),
      addressBook: _EmptyBook(),
    );

    await tester.tap(find.text(en.stepContinue).first);
    await tester.pumpAndSettle();

    expect(find.text(en.addNewAddress), findsOneWidget);
    // the one-screen bar's duplicate is not drawn here: the step is the way in
    expect(find.text('Add a delivery address'), findsNothing);
  });
}
