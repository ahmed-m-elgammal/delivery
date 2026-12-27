import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

import '../../l10n/app_localizations.dart';
import '../checkout/pending_promo.dart';
import '../checkout/service_area.dart';
import '../profile/profile_wiring.dart';
import 'address_autofill.dart';
import 'home_wiring.dart';

/// Opening the cart from the customer home: the guest gate, the address line the
/// order goes to, and the route that carries the cart's wiring.
///
/// It sits beside [customerHome] rather than inside it because the home is
/// shared by the sign-in path and a restored session, and this is the longest
/// thing either of them builds. The "already opening" guard is a field here so a
/// double tap on the cart icon still cannot push two carts.
class HomeCartOpener {
  HomeCartOpener(
    this.w, {
    required this.homeContext,
    required this.isGuest,
    required this.signIn,
  });

  final CustomerHomeWiring w;
  final BuildContext homeContext;
  final bool isGuest;
  final Future<void> Function() signIn;
  bool _opening = false;

  Future<void> open({VoidCallback? onBrowse}) async {
    if (_opening) return;
    _opening = true;
    try {
      // Ali 52467270: every cart entry routes guests to
      // sign-in first
      if (isGuest) {
        await signIn();
        return;
      }
      final l10n = AppLocalizations.of(homeContext);
      // a configured build shows the address the order goes to
      final addressLine = w.orderPlacement == null
          ? l10n.checkoutAddressLine
          : await defaultAddressLine(w.addresses) ?? l10n.checkoutNoAddress;
      if (!homeContext.mounted) return;
      await Navigator.of(homeContext).push(
        AppPageRoute<void>(
          builder: (cartContext) => CartScreen(
            cartRepository: w.cart,
            promoRepository: w.promo,
            ordersRepository: w.orders,
            catalog: w.catalog,
            quoteSource: w.orderPlacement is CartQuoteSource
                ? w.orderPlacement as CartQuoteSource
                : null,
            scheduleSource: w.orderPlacement is ScheduleSlotSource
                ? w.orderPlacement as ScheduleSlotSource
                : null,
            orderPlacement: w.orderPlacement,
            addressBook: w.orderPlacement is AddressBook
                ? w.orderPlacement as AddressBook
                : null,
            autofill: addressAutofill(),
            locationService: w.orderPlacement == null
                ? null
                : const GeolocatorLocationService(),
            onBrowseVendors: onBrowse == null
                ? null
                : () {
                    onBrowse();
                    Navigator.of(cartContext).pop();
                  },
            initialPromoCode: takePendingPromoCode(),
            addressLine: addressLine,
            onOpenLink: w.onOpenLink,
            policy: w.checkoutPolicy,
            etaLine: serviceAreaLine(
              w.serviceArea,
              Localizations.localeOf(homeContext).languageCode,
              AppLocalizations.of(homeContext),
            ),
            // replace the cart so Back from tracking lands
            // on home, not on an empty cart
            onTrackOrder: () => Navigator.of(
              cartContext,
            ).pushReplacement(AppPageRoute<void>(builder: (_) => w.tracking())),
          ),
        ),
      );
    } finally {
      _opening = false;
    }
  }
}
