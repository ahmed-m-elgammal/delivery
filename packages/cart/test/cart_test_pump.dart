import 'package:cart/cart.dart';
import 'package:help/help.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:location/location.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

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
  SupportContacts support = const SupportContacts.none(),
  void Function(Uri link)? onOpenLink,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  // one cart instance for the screen and the view model, so the previews and
  // the price they are given are about the same cart
  final cartRepository = empty
      ? InMemoryCartRepository()
      : InMemoryCartRepository.fixture();
  final quoteSource = _FixtureQuoteSource(cartRepository);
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
            quoteSource: quoteSource,
            ordersRepository: failureCode != null
                ? _CodedFailingOrdersRepository(failureCode)
                : failPlacement
                ? _FailingOrdersRepository()
                : noAddress
                ? _NoAddressOrdersRepository()
                : InMemoryOrdersRepository(),
            addressBook: addressBook,
          );
          if (note != null) vm.setNote(note);
          return vm;
        }(),
        cartRepository: cartRepository,
        promoRepository: const FakePromoRepository(),
        quoteSource: quoteSource,
        ordersRepository: InMemoryOrdersRepository(),
        orderPlacement: placement,
        locationService: locationService,
        addressBook: addressBook,
        onOpenLink: onOpenLink,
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
    // real flow: type the code, apply, let the fake validation land
    await tester.enterText(find.byType(TextField).first, promoCode);
    await tester.pump();
    final vm = tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;
    await tester.runAsync(() => vm.applyPromo(promoCode));
    // let the label float and the error fade in before capture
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

/// The server's price for the fixture cart, worked out the way quote_cart does:
/// each line at the cart's own unit price plus the vendor's delivery fee. The
/// previews are about layout and copy, so the numbers only have to be the ones
/// the cart holds; a test that needs a refused quote supplies its own source.
class _FixtureQuoteSource implements CartQuoteSource {
  _FixtureQuoteSource(this.repository);

  final CartRepository repository;

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async {
    final parts = repository.parts.value;
    final byVariant = <String, CartLine>{
      for (final part in parts)
        for (final line in part.lines) line.product.id: line,
    };
    final quoted = <CartQuoteLine>[];
    for (final line in lines) {
      final cartLine = byVariant[line.variantId];
      final unit = cartLine?.unitPricePiasters ?? 0;
      quoted.add(
        CartQuoteLine(
          variantId: line.variantId,
          unitPricePiasters: unit,
          lineTotalPiasters: unit * line.quantity,
          quantity: line.quantity,
          optionIds: line.optionIds,
          nameEn: cartLine?.product.nameEn,
          nameAr: cartLine?.product.nameAr,
        ),
      );
    }
    final items = quoted.fold<int>(0, (sum, line) => sum + line.lineTotalPiasters);
    final fee = fulfilment == Fulfilment.pickup
        ? 0
        : parts.fold<int>(0, (sum, part) => sum + part.vendor.deliveryFeePiasters);
    return CartQuote(
      itemsTotalPiasters: items,
      deliveryFeePiasters: fee,
      totalPiasters: items + fee,
      mode: 'flat',
      lines: quoted,
    );
  }
}
