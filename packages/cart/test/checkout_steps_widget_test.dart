import 'package:cart/cart.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

import 'cart_test_pump.dart';

/// A saved address book, so the address step has something to pick.
class _Book implements AddressBook {
  @override
  Future<List<CustomerAddress>> addresses() async => const [
    CustomerAddress(id: 'a1', line: '12 Nile St, Giza', phone: '01000000001'),
  ];
}

/// An address book that cannot be read: the customer must be told, and offered
/// a way to try again, instead of meeting a disabled Continue with no reason.
class _BrokenBook implements AddressBook {
  int reads = 0;

  @override
  Future<List<CustomerAddress>> addresses() async {
    reads++;
    throw StateError('the address book is unreachable');
  }
}

/// A placement that can save an address, so the address form has a door.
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

/// The step flow itself: back, the address the customer just added, and a
/// failed address read. These are the paths no test covered while the checkout
/// was one screen.
void main() {
  const phone = Size(1170, 2532);

  // skipOffstage: false - a route pushed over the checkout leaves the screen in
  // the tree but off stage, and its state is still the one to ask
  CartViewModel modelOf(WidgetTester tester) => tester
      .widget<CartScreen>(find.byType(CartScreen, skipOffstage: false))
      .viewModel!;

  testWidgets('back from the payment step returns to the address step', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      addressBook: _Book(),
    );
    await walkToPayment(tester, const Locale('en'));

    // the confirm is on screen, so the walk landed where it said it did
    expect(find.textContaining(en.placeOrder('').split(' · ').first), findsWidgets);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // step 2, not out of the checkout
    expect(find.text(en.addressPickerTitle), findsOneWidget);
    expect(find.byType(CartScreen), findsOneWidget);
  });

  testWidgets('the system back gesture goes back a step, not out', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      addressBook: _Book(),
    );
    await walkToPayment(tester, const Locale('en'));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text(en.addressPickerTitle), findsOneWidget);
    expect(find.byType(CartScreen), findsOneWidget);
  });

  testWidgets('a failed address read says so and offers a retry', (
    tester,
  ) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    final book = _BrokenBook();
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      addressBook: book,
    );

    await tester.tap(find.text(en.stepContinue).first);
    await tester.pumpAndSettle();

    expect(find.text(en.addressesLoadFailed), findsOneWidget);
    final retry = find.text(en.addressesRetry);
    expect(retry, findsOneWidget);

    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(book.reads, greaterThan(1));
  });

  testWidgets('the address step never places the order', (tester) async {
    final en = await CartLocalizations.delegate.load(const Locale('en'));
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: phone,
      addressBook: _Book(),
      placement: _SavingPlacement(),
      locationService: _NoFix(),
    );

    await tester.tap(find.text(en.stepContinue).first);
    await tester.pumpAndSettle();

    // the button the customer reaches for when they have no address yet
    expect(find.text(en.addNewAddress), findsOneWidget);
    await tester.tap(find.text(en.addNewAddress));
    await tester.pumpAndSettle();

    // the address form, not a placed order: saving an address on step 2 must
    // never send the order, which is step 3's button alone
    expect(modelOf(tester).placedOrder, isNull);
  });
}
