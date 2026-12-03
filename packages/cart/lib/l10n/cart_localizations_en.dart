// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'cart_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class CartLocalizationsEn extends CartLocalizations {
  CartLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get checkoutTitle => 'Checkout';

  @override
  String get deliverTo => 'Deliver to';

  @override
  String get changeAddress => 'Change';

  @override
  String get addMoreItems => 'Add more items';

  @override
  String get itemsLabel => 'Items';

  @override
  String get deliveryLabel => 'Delivery';

  @override
  String get discountLabel => 'Discount';

  @override
  String get totalLabel => 'Total';

  @override
  String get promoCodeHint => 'Promo code';

  @override
  String get applyPromo => 'Apply';

  @override
  String get invalidPromo => 'This code doesn\'t work. Check it and try again.';

  @override
  String get removePromo => 'Remove';

  @override
  String get cashOnDelivery => 'Cash on delivery';

  @override
  String get payTheRider => 'Pay the rider when it arrives';

  @override
  String get freeCancelNote =>
      'Free cancel for 5 minutes, or until the vendor accepts.';

  @override
  String placeOrder(String total) {
    return 'Place order · $total';
  }

  @override
  String get orderPlacedTitle => 'Order placed!';

  @override
  String orderPlacedMessage(String orderNumber) {
    return 'The vendor will confirm your order shortly. Order number: $orderNumber.';
  }

  @override
  String get orderPlacedTrack => 'Track your order';

  @override
  String get orderPlaceFailed =>
      'Couldn\'t place your order. Please try again.';

  @override
  String get cashOnlyNote => 'Cash only. No card, no online payment.';

  @override
  String get needHelpWhatsApp => 'Need help? WhatsApp us';

  @override
  String get emptyCartTitle => 'Your cart is empty';

  @override
  String get emptyCartMessage =>
      'Browse vendors near you and add items to your cart.';

  @override
  String get browseVendors => 'Browse vendors';

  @override
  String get mapPlaceholder => 'map · dropped pin';

  @override
  String get currencyEgp => 'EGP';

  @override
  String moneyAmount(String amount, String currency) {
    return '$amount $currency';
  }

  @override
  String get specialRequestLabel => 'Special request (optional)';

  @override
  String get specialRequestHint =>
      'No spicy, extra bread, call me when you arrive';
}
