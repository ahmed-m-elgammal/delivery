import 'package:auth/auth.dart';
import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, debugPrint;
import 'package:help/help.dart';
import 'package:notifications/notifications.dart';
import 'package:orders/orders.dart';
import 'package:profile/profile.dart';
import 'package:promo/promo.dart';
import 'package:settings/settings.dart';

import '../checkout/service_area.dart';
import '../customer/checkout_policy.dart';
import '../customer/reorder_limits.dart';
import '../profile/profile_wiring.dart';
import '../rider/rider_self_signup.dart';
import '../support_wiring.dart';
import 'crash_reporting.dart';

/// The repositories built after Supabase connects, but not yet published to the
/// app. The composition root publishes these only if the wiring finishes.
class BackendServices {
  const BackendServices({
    required this.orders,
    required this.orderPlacement,
    required this.catalog,
    required this.itemPricing,
    required this.dishSearch,
    required this.cart,
    required this.promo,
    required this.offerPopup,
    required this.push,
    required this.settings,
    required this.addresses,
  });

  final OrdersRepository orders;
  final OrderPlacement? orderPlacement;
  final CatalogRepository catalog;
  final ItemPricing? itemPricing;
  final DishSearchRepository dishSearch;
  final CartRepository cart;
  final PromoRepository promo;
  final OfferPopupViewModel? offerPopup;
  final PushService? push;
  final SettingsRepository settings;
  final AddressRepository addresses;
}

/// Client-bound constructors and reads supplied by the composition root.
/// Read functions stay callbacks so the orchestration can run them either
/// sequentially or together without changing this seam.
class BackendWiringPlan {
  const BackendWiringPlan({
    required this.gateway,
    required this.restoredSession,
    required this.services,
    required this.restoreCart,
    required this.readServiceArea,
    required this.readSupportContacts,
    required this.readReorderLimits,
    required this.readCheckoutPolicy,
    required this.readRiderSelfSignup,
  });

  final AuthGateway gateway;
  final RestoredSession? restoredSession;
  final BackendServices services;
  /// Refills the cart from what was saved, and gives up at [until]: a cart
  /// restoration is a read per vendor, so it needs a deadline of its own.
  final Future<void> Function(DateTime until) restoreCart;
  final Future<ServiceArea?> Function() readServiceArea;
  final Future<SupportContacts> Function() readSupportContacts;
  final Future<ReorderLimits> Function() readReorderLimits;
  final Future<CheckoutPolicy> Function() readCheckoutPolicy;
  final Future<bool> Function() readRiderSelfSignup;
}

/// Everything the app publishes after the client-dependent wiring succeeds.
/// A failed setup returns the unavailable gateway and no partial repositories.
class BackendWiringResult {
  const BackendWiringResult({
    required this.gateway,
    required this.restoredSession,
    required this.services,
    required this.serviceArea,
    required this.supportContacts,
    required this.reorderLimits,
    required this.checkoutPolicy,
    required this.riderSelfSignup,
  });

  final AuthGateway gateway;
  final RestoredSession? restoredSession;
  final BackendServices? services;
  final ServiceArea? serviceArea;
  final SupportContacts supportContacts;
  final ReorderLimits reorderLimits;
  final CheckoutPolicy checkoutPolicy;
  final bool riderSelfSignup;

  factory BackendWiringResult.unavailable() => BackendWiringResult(
    gateway: const UnavailableAuthGateway(),
    restoredSession: null,
    services: null,
    serviceArea: null,
    supportContacts: const SupportContacts.none(),
    reorderLimits: ReorderLimits.oneVendor,
    checkoutPolicy: CheckoutPolicy.unknown,
    riderSelfSignup: false,
  );
}

typedef StartupFailureReporter = Future<void> Function(
  Object error,
  StackTrace stack,
  {required bool fatal}
);

/// Elapsed time since the settings group started. Production uses a stopwatch;
/// tests can supply a fake clock.
typedef StartupElapsedClock = Duration Function();

/// Constructs every client-bound service and the callbacks the read
/// orchestration uses. Called inside [wireBackend]'s failure guard.
BackendWiringPlan prepareBackendWiring(
  SupabaseAuthGateway gateway,
  Stopwatch startupClock,
) {
  final ordersGateway = SupabaseOrdersGateway.initialized();
  final placement = SupabaseOrderPlacement(ordersGateway);
  final orders = SupabaseOrdersRepository(
    ordersGateway,
    placement,
    // the tracking screen watches the customer's own order (0038)
    live: SupabaseOrderLiveUpdates.initialized(),
  );
  final catalog = SupabaseCatalogRepository(
    SupabaseCatalogGateway.initialized(),
  );
  final itemPricing = SupabaseItemPricing.initialized();
  final dishSearch = SupabaseDishSearchRepository.initialized();
  final cart = PersistentCartRepository(store: PrefsCartStore());
  final promo = SupabasePromoRepository.initialized();
  final offerPopup = OfferPopupViewModel(
    SupabaseOfferRepository.initialized(),
    seen: PrefsSeenOffers(),
  );
  // the rider home is hosted in the same PushHost (0130, 0133)
  final push = PushService(
    gateway: FirebasePushGateway(),
    registry: SupabaseDeviceTokenRegistry.initialized(),
    platform: defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
    locale: pushLocaleCode,
  );
  final settings = settingsRepository(configured: true, push: push);
  final addresses = addressRepository(configured: true);

  return BackendWiringPlan(
    gateway: gateway,
    restoredSession: gateway.restoredSession,
    services: BackendServices(
      orders: orders,
      orderPlacement: placement,
      catalog: catalog,
      itemPricing: itemPricing,
      dishSearch: dishSearch,
      cart: cart,
      promo: promo,
      offerPopup: offerPopup,
      push: push,
      settings: settings,
      addresses: addresses,
    ),
    restoreCart: (until) async {
      await cart.restore(catalog, until: until);
      startupTick(startupClock, 'cart restored');
    },
    readServiceArea: () async {
      final value = await readServiceArea(ordersGateway);
      startupTick(startupClock, 'service area');
      return value;
    },
    readSupportContacts: () async {
      final value = await readSupportContacts(ordersGateway);
      startupTick(startupClock, 'support contacts');
      return value;
    },
    readReorderLimits: () async {
      final value = await readReorderLimits(ordersGateway);
      startupTick(startupClock, 'reorder limits');
      return value;
    },
    readCheckoutPolicy: () async {
      final value = await readCheckoutPolicy(ordersGateway);
      startupTick(startupClock, 'checkout policy');
      return value;
    },
    readRiderSelfSignup: () async {
      final value = await readRiderSelfSignup(ordersGateway);
      startupTick(startupClock, 'rider self signup');
      return value;
    },
  );
}

/// Builds and reads the post-connect backend wiring. Any unexpected failure
/// reports once and returns the same honest unavailable state as a failed auth
/// connection, rather than publishing a partially live set of repositories.
Future<BackendWiringResult> wireBackend({
  required BackendWiringPlan Function() prepare,
  required StartupFailureReporter reportError,
  StartupElapsedClock? elapsedClock,
}) async {
  try {
    final plan = prepare();
    ServiceArea? serviceArea;
    var supportContacts = const SupportContacts.none();
    var reorderLimits = ReorderLimits.oneVendor;
    var checkoutPolicy = CheckoutPolicy.unknown;
    var riderSelfSignup = false;
    var timedOut = false;

    // Cart restoration changes repository state, so it is given its own
    // deadline rather than the settings-value one: the same wall-clock budget,
    // but the repository stops adding lines when it passes, so a slow network
    // cannot publish a cart that changes under the customer a minute later.
    final cartDeadline = DateTime.now().add(AppDuration.backendRequest);
    final cartRestoration = plan.restoreCart(cartDeadline);
    // The settings deadline starts at this independent read group.
    final readClock = Stopwatch()..start();
    final elapsed = elapsedClock ?? (() => readClock.elapsed);

    Future<void> serviceAreaRead() async {
      serviceArea = await plan.readServiceArea();
    }

    Future<void> supportContactsRead() async {
      supportContacts = await plan.readSupportContacts();
    }

    Future<void> reorderLimitsRead() async {
      reorderLimits = await plan.readReorderLimits();
    }

    Future<void> checkoutPolicyRead() async {
      checkoutPolicy = await plan.readCheckoutPolicy();
    }

    Future<void> riderSelfSignupRead() async {
      riderSelfSignup = await plan.readRiderSelfSignup();
    }

    // Snapshot in the timeout handler so late settings cannot update the
    // returned result while cart restoration finishes.
    ServiceArea? serviceAreaAtCap;
    var supportContactsAtCap = const SupportContacts.none();
    var reorderLimitsAtCap = ReorderLimits.oneVendor;
    var checkoutPolicyAtCap = CheckoutPolicy.unknown;
    var riderSelfSignupAtCap = false;

    final reads = Future.wait<void>(
      [
        serviceAreaRead(),
        supportContactsRead(),
        reorderLimitsRead(),
        checkoutPolicyRead(),
        riderSelfSignupRead(),
      ],
      eagerError: false,
    ).then<void>((_) {});
    final remaining = AppDuration.backendRequest - elapsed();
    final settingsWithTimeout = reads.timeout(
      remaining.isNegative ? Duration.zero : remaining,
      onTimeout: () {
        timedOut = true;
        serviceAreaAtCap = serviceArea;
        supportContactsAtCap = supportContacts;
        reorderLimitsAtCap = reorderLimits;
        checkoutPolicyAtCap = checkoutPolicy;
        riderSelfSignupAtCap = riderSelfSignup;
      },
    );
    // Await both: the cart is state, the capped settings are plain values. The
    // cart's own deadline is inside the repository; this timeout is the
    // backstop for a read that never returns at all, so the first frame cannot
    // wait on it.
    final cartWithBackstop = cartRestoration.timeout(
      AppDuration.backendRequest,
      onTimeout: () {
        timedOut = true;
      },
    );
    await Future.wait<void>(
      [cartWithBackstop, settingsWithTimeout],
      eagerError: false,
    );
    return BackendWiringResult(
      gateway: plan.gateway,
      restoredSession: plan.restoredSession,
      services: plan.services,
      serviceArea: timedOut ? serviceAreaAtCap : serviceArea,
      supportContacts: timedOut ? supportContactsAtCap : supportContacts,
      reorderLimits: timedOut ? reorderLimitsAtCap : reorderLimits,
      checkoutPolicy: timedOut ? checkoutPolicyAtCap : checkoutPolicy,
      riderSelfSignup: timedOut ? riderSelfSignupAtCap : riderSelfSignup,
    );
  } on Object catch (error, stack) {
    try {
      await reportError(error, stack, fatal: false);
    } on Object catch (reportError, reportStack) {
      debugPrint('startup: unable to report backend wiring failure: '
          '$reportError\n$reportStack');
    }
    return BackendWiringResult.unavailable();
  }
}

/// Starts rider-only wiring after the customer services have been published.
/// If a rider constructor or the dialer check fails, keep the customer services
/// live and leave the dialer unset.
Future<void Function(Uri)?> connectRiderAfterServices({
  required BackendServices? services,
  required void Function() connectRider,
  required Future<void Function(Uri)?> Function() riderDialer,
  required StartupFailureReporter reportError,
}) async {
  if (services == null) return null;
  try {
    connectRider();
    return await riderDialer();
  } on Object catch (error, stack) {
    try {
      await reportError(error, stack, fatal: false);
    } on Object catch (reportError, reportStack) {
      debugPrint('startup: unable to report rider wiring failure: '
          '$reportError\n$reportStack');
    }
    return null;
  }
}
