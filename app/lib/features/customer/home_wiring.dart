import 'package:catalog/catalog.dart';
import 'package:balance/balance.dart';
import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:help/help.dart';
import 'package:legal/legal.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notifications/notifications.dart';
import 'package:orders/orders.dart';
import 'package:profile/profile.dart';
import 'package:promo/promo.dart';
import 'package:settings/settings.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../checkout/pending_promo.dart';
import '../checkout/service_area.dart';
import '../legal/legal_wiring.dart';
import '../profile/app_version.dart';
import '../profile/last_order_date.dart';
import '../profile/profile_wiring.dart';
import '../rider/rider_wiring.dart';
import 'address_autofill.dart';

/// Opens the branch's number in the dialer. The vendor page only offers the
/// button when the branch has a phone, so the link always has a number.
Future<void> callNumber(String phone) async {
  final uri = telUri(phone);
  if (uri == null) return;
  await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
}

/// Opens the branch's number in WhatsApp; the web link opens the app when it
/// is installed and the browser when it is not.
Future<void> messageNumber(String phone) async {
  final uri = whatsAppUri(phone);
  if (uri == null) return;
  await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
}

/// The home header's address selector (Ali 84150019 point 1: the address comes
/// first because the delivery fee and the vendor list hang off it).
///
/// The sheet lists the customer's saved addresses, the same sheet checkout
/// opens, and the pick is saved as their default. That is what keeps home,
/// checkout and profile on one address instead of three separate picks.
/// Answers the line to show in the header, or null when the customer
/// dismissed the sheet.
Future<String?> pickHomeAddress(
  BuildContext context,
  CustomerHomeWiring w,
) async {
  final saved = await w.addresses.fetch();
  if (!context.mounted) return null;
  final answer = await showAddressPickerSheet(
    context,
    addresses: [for (final address in saved) _checkoutAddress(address)],
    selectedId: _defaultAddressId(saved),
    // with no backend behind the sheet there is no address screen to open
    canAddNew: w.orderPlacement != null,
  );
  if (!context.mounted || answer == null) return null;
  if (answer == addNewAddressAnswer) return _saveNewHomeAddress(context, w);
  for (final address in saved) {
    if (address.id != answer) continue;
    await w.addresses.setDefault(answer);
    return address.line;
  }
  return null;
}

/// The saved address as checkout shows it, so both screens name the same list
/// the same way.
CustomerAddress _checkoutAddress(SavedAddress address) => CustomerAddress(
  id: address.id,
  line: address.line,
  phone: address.phone ?? '',
  label: address.label,
  isDefault: address.isDefault,
);

String? _defaultAddressId(List<SavedAddress> saved) {
  for (final address in saved) {
    if (address.isDefault) return address.id;
  }
  return null;
}

/// A new address saved from the header becomes the default too, so the order
/// that follows goes where the customer just pointed.
Future<String?> _saveNewHomeAddress(
  BuildContext context,
  CustomerHomeWiring w,
) async {
  final placement = w.orderPlacement;
  if (placement == null) return null;
  final saved = await openAddressScreen(
    context,
    placement: placement,
    locationService: const GeolocatorLocationService(),
    autofill: addressAutofill(),
    addressBook: placement is AddressBook ? placement as AddressBook : null,
  );
  if (saved == null) return null;
  await w.addresses.setDefault(saved.id);
  return saved.line;
}

/// The customer home, shared by the sign-in path and a restored session.
Widget customerHome(
  BuildContext homeContext, {
  required bool isGuest,
  required CustomerHomeWiring w,
}) {
  Future<void> signIn() =>
      Navigator.of(homeContext)
          .pushReplacement(AppPageRoute<void>(builder: (_) => w.login()));
  void trackOrder() =>
      Navigator.of(homeContext)
          .push(AppPageRoute<void>(builder: (_) => w.tracking()));
  var cartOpening = false;
  Future<void> openCart({VoidCallback? onBrowse}) async {
    if (cartOpening) return;
    cartOpening = true;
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
            // paying from the balance: the orders seam when it can, and the
            // balance seam for the figure the checkout offers
            balancePlacement: w.orders is BalanceOrderPlacement
                ? w.orders as BalanceOrderPlacement
                : null,
            // both or neither: a row the customer can pick and the server
            // cannot honour would place a cash order he did not choose
            readBalance: w.balance == null || w.orders is! BalanceOrderPlacement
                ? null
                : () => w.balance!.balance(),
            catalog: w.catalog,
            quoteSource: w.orderPlacement is CartQuoteSource
                ? w.orderPlacement as CartQuoteSource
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
      cartOpening = false;
    }
  }

  final home = HomeScreen(
    repository: w.catalog,
    dishSearchRepository: w.dishSearch,
    ordersRepository: w.orders,
    cartRepository: w.cart,
    itemPricing: w.itemPricing,
    isGuest: isGuest,
    onSignIn: signIn,
    onTrackOrder: trackOrder,
    onApplyPromoCode: (code) => pendingPromoCode.value = code,
    onCall: callNumber,
    onWhatsApp: messageNumber,
    addressLoader: () => defaultAddressLine(w.addresses),
    addressPointLoader: () => defaultAddressPoint(w.addresses),
    // the map half of the home: the same vendors as pins, with the credit the
    // Open Database License asks for, from the module that owns that string
    mapCreditText: LocationLocalizations.of(homeContext).mapAttribution,
    addressPicker: () => pickHomeAddress(homeContext, w),
    // a guest never reaches the Profile screen, so the same footer the
    // signed-in screen ends with sits under its sign-in prompt: the two legal
    // links and the version, one tap from the bundled documents, and one legal
    // treatment in the app instead of a card here and links there
    guestLegal: SettingsFooter(
      onOpenTerms: () => openLegal(homeContext, LegalDocument.terms),
      onOpenPrivacy: () => openLegal(homeContext, LegalDocument.privacy),
      version: appVersion,
    ),
    onOrderAgain: (order, openBrowse) async {
      final result = await ReorderUseCase(
        catalog: w.catalog,
        cart: w.cart,
        limits: w.reorderLimits,
      )(order);
      if (!homeContext.mounted) return;
      final l10n = CartLocalizations.of(homeContext);
      // The reason is picked in the cart package, not here: a cart at its
      // vendor cap must not be reported as a menu that lost the items.
      final told = reorderMessage(result, w.reorderLimits.vendorLimit, l10n);
      if (told != null) {
        ScaffoldMessenger.of(homeContext)
            .showSnackBar(SnackBar(content: Text(told)));
      }
      if (result.isEmpty) return;
      await openCart(onBrowse: openBrowse);
    },
    offerPopup: w.offerPopup,
    // the Order history subtitle needs the customer's newest past order; the
    // read is the orders module's, the row is the settings module's, so the
    // composition root joins them here
    profileTabBuilder: (openOrders) => LastOrderDate(
      repository: w.orders,
      builder: (lastOrder) => profileTab(
        repository: w.settings,
        openOrders: openOrders,
        lastOrder: lastOrder,
        balance: w.balance,
        openBalance: w.balance == null
            ? null
            : () => Navigator.of(homeContext).push(
                AppPageRoute<void>(
                  builder: (_) => BalanceScreen(repository: w.balance!),
                ),
              ),
        openAddresses: () => Navigator.of(homeContext).push(
          AppPageRoute<void>(
            builder: (_) => SavedAddressesScreen(repository: w.addresses),
          ),
        ),
        openProfileEditor: () => Navigator.of(homeContext).push<bool>(
          AppPageRoute<bool>(
            builder: (_) => ProfileEditScreen(repository: w.settings),
          ),
        ),
        openTerms: () => openLegal(homeContext, LegalDocument.terms),
        openPrivacy: () => openLegal(homeContext, LegalDocument.privacy),
        riderSelfSignup: riderSelfSignup,
        onSignedOut: () {
          // the next person to sign in finds neither this cart nor this role
          w.cart.clear();
          clearRiderRole();
          Navigator.of(homeContext).pushAndRemoveUntil(
            AppPageRoute<void>(builder: (_) => w.login()),
            (_) => false,
          );
        },
      ),
    ),
    onViewCart: openCart,
  );
  final hosted = PushHost(
    service: w.push,
    onOpenOrder: w.onOpenOrder,
    child: home,
  );
  // A signed-in customer is asked on Home, not only at order tracking: a
  // customer who signs in and browses never reaches tracking, so the ask that
  // lived there alone meant nobody who had not ordered was ever asked, and no
  // token was ever registered. Ali, 17 Dec 2026: the app "didn't ask for
  // notifications permission at all". Guests are not asked: a guest cannot
  // order, and 0039 gives them no users row for a token to hang on.
  return isGuest ? hosted : PushPromptHost(service: w.push, child: hosted);
}

/// What the customer home needs from the composition root in `main.dart`.
///
/// The home is built by the sign-in path and by a restored session, so its
/// wiring lives here rather than in `main.dart`: that file stays the file that
/// starts the app, and the two routes the home needs come in as builders.
class CustomerHomeWiring {
  const CustomerHomeWiring({
    required this.catalog,
    required this.dishSearch,
    required this.orders,
    required this.cart,
    required this.itemPricing,
    required this.settings,
    required this.addresses,
    this.balance,
    required this.login,
    required this.tracking,
    required this.promo,
    required this.reorderLimits,
    required this.onOpenOrder,
    this.push,
    this.offerPopup,
    this.orderPlacement,
    this.serviceArea,
    this.support = const SupportContacts.none(),
    this.checkoutPolicy = CheckoutPolicy.unknown,
    this.onOpenLink,
  });

  final CatalogRepository catalog;
  final DishSearchRepository dishSearch;
  final OrdersRepository orders;
  final CartRepository cart;

  /// The server's price for a configured line (flow 1.4). Null on a build with
  /// no backend, where the item page shows the menu's own price.
  final ItemPricing? itemPricing;
  final SettingsRepository settings;
  final AddressRepository addresses;

  /// The customer's refund balance: the row on the profile tab, and the screen
  /// it opens.
  final BalanceRepository? balance;
  final PromoRepository promo;

  /// How many vendors Order again may restore, read from the dashboard
  /// settings at start (features/customer/reorder_limits.dart).
  final ReorderLimits reorderLimits;

  /// A tapped order push, which opens the customer's live order.
  final ValueChanged<PushMessage> onOpenOrder;

  /// Login, and the order tracking screen, as the app builds them.
  final Widget Function() login;
  final Widget Function() tracking;

  final PushService? push;
  final OfferPopupViewModel? offerPopup;
  final OrderPlacement? orderPlacement;

  /// The area the backend says it serves, read once at start; null when it
  /// names no place, and checkout then draws no area line.
  final ServiceArea? serviceArea;

  /// The support number the order screens offer (rules-v1 6.2); none
  /// configured draws no support control at all.
  final SupportContacts support;

  /// The backend's checkout policy (the free-cancel window), read once at
  /// start; unknown draws no promise.
  final CheckoutPolicy checkoutPolicy;

  /// Opens a `tel:` or `wa.me` link; null on a build with no dialler, and the
  /// cart then leaves its help row out.
  final void Function(Uri link)? onOpenLink;
}
