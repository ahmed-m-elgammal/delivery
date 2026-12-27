import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_quote_fake.dart';

/// Shared pump for the cart previews: real brand theme and fonts, the
/// composition-root fakes, optional note/promo/placement flows driven
/// like the user would (screen-per-PR previews go to Ali, Telegram
/// 52201666).
Future<void> pumpCart(
  WidgetTester tester,
  Locale locale, {
  required bool empty,
  required Size size,
  String? note,
  String? promoCode,
  bool place = false,
  bool failPlacement = false,
  String? failureCode,
  bool noAddress = false,
  bool pickup = false,
  OrderPlacement? placement,
  LocationService? locationService,
  AddressBook? addressBook,
  void Function(Uri link)? onOpenLink,
  CartQuoteSource? quoteSource,
  DateTime Function()? clock,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  // one cart instance for the screen and the view model, so the previews and
  // the price they are given are about the same cart
  final cartRepository = empty
      ? InMemoryCartRepository()
      : InMemoryCartRepository.fixture();
  final quote = quoteSource ?? FixtureQuoteSource(cartRepository);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      // the banner is not part of the app a customer sees, and a full-screen
      // capture would otherwise carry it into the review screenshots
      debugShowCheckedModeBanner: false,
      theme: brandTestTheme(),
      localizationsDelegates: const [
        ...CartLocalizations.localizationsDelegates,
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CartLocalizations.supportedLocales,
      home: CartScreen(
        viewModel: () {
          final vm = CartViewModel(
            cartRepository: cartRepository,
            promoRepository: const FakePromoRepository(),
            quoteSource: quote,
            ordersRepository: failureCode != null
                ? _CodedFailingOrdersRepository(failureCode)
                : failPlacement
                ? _FailingOrdersRepository()
                : noAddress
                ? _NoAddressOrdersRepository()
                : InMemoryOrdersRepository(),
            addressBook: addressBook,
            clock: clock,
            policy: const CheckoutPolicy(
              cancelWindowMinutes: 5,
              scheduledFreeCancelMinutes: 60,
            ),
          );
          if (note != null) vm.setNote(note);
          return vm;
        }(),
        cartRepository: cartRepository,
        promoRepository: const FakePromoRepository(),
        quoteSource: quote,
        ordersRepository: InMemoryOrdersRepository(),
        orderPlacement: placement,
        locationService: locationService,
        addressBook: addressBook,
        onOpenLink: onOpenLink,
        // the dashboard's windows, so the previews show the lines a configured
        // build draws: cancel_window_min for an order for now, and
        // scheduled_free_cancel_before_min - 60 as 0010 seeds it - for one with
        // a chosen time. Without the second, promise(scheduled: true) is null
        // and the scheduled frames draw no free-cancel line at all, which is
        // the unread-setting state rather than the shipped one.
        policy: const CheckoutPolicy(
          cancelWindowMinutes: 5,
          scheduledFreeCancelMinutes: 60,
        ),
        addressLine: locale.languageCode == 'ar'
            ? 'شارع السلام، عمارة 12، الدور 3'
            : 'El Salam St, building 12, floor 3',
        etaLine: locale.languageCode == 'ar'
            ? 'العريش · 8 دقايق'
            : 'Al Arish · 8 min away',
      ),
    ),
  );
  await tester.pump();
  if (pickup) {
    // real flow: the customer taps the pickup choice
    final vm = tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;
    vm.setFulfilment(Fulfilment.pickup);
    await tester.pumpAndSettle();
  }
  if (place) {
    // real flow: tap Place order and let the fake placement land
    final vm = tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;
    await tester.runAsync(vm.placeOrder);
    await tester.pumpAndSettle();
  }
  if (promoCode != null) {
    // the code the customer picked on the home page: applied when the cart
    // opens, through the same validation a typed code gets
    final vm = tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;
    await tester.runAsync(() => vm.applyPromo(promoCode));
    await tester.pumpAndSettle();
  }
}

/// Placement is refused with no_address, so the checkout-to-address routing
/// state can be captured.
class _NoAddressOrdersRepository extends InMemoryOrdersRepository {
  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw const OrderFailure(OrderFailure.noAddress);
}

/// Placement always fails, so the inline error state can be captured
/// (reviewer N7 on PR #48).
class _FailingOrdersRepository extends InMemoryOrdersRepository {
  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw StateError('network down');
}

/// Placement is refused with the backend's own code, so one refusal line can be
/// asserted instead of the generic one.
class _CodedFailingOrdersRepository extends InMemoryOrdersRepository {
  _CodedFailingOrdersRepository(this.code);

  final String code;

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw OrderFailure(code);
}
