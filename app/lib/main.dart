import 'package:auth/auth.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart'
    show kReleaseMode, TargetPlatform, defaultTargetPlatform;
import 'package:help/help.dart';
import 'package:legal/legal.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notifications/notifications.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo.dart';
import 'package:profile/profile.dart';
import 'package:promo/promo_testing.dart';
import 'package:settings/settings.dart';

import 'features/legal/legal_wiring.dart';
import 'features/profile/profile_wiring.dart';
import 'features/rider/rider_self_signup.dart';
import 'features/rider/rider_wiring.dart';
import 'features/splash/splash_screen.dart';
import 'firebase_options.dart';
import 'features/customer/home_wiring.dart';
import 'features/customer/checkout_policy.dart';
import 'features/customer/reorder_limits.dart';
import 'features/checkout/service_area.dart';
import 'features/support_wiring.dart';
import 'l10n/app_localizations.dart';

/// Pre-backend fixture cart, created once at startup (B12: route
/// builders re-run on MediaQuery/locale/theme changes, so creating the
/// instance inside the builder would silently reset the cart and split
/// view models onto different instances).
CartRepository _cartRepository = InMemoryCartRepository.fixture();

/// Promo pricing, created once at startup (same B12 composition-root rule
/// as the cart): the backend on a configured build, fixtures on a demo one.
PromoRepository _promoRepository = const FakePromoRepository();

/// The newest live offer for the home popup, shown once per offer on this
/// device (same
/// B12 rule). Null on a demo build, which has no backend to read offers from.
OfferPopupViewModel? _offerPopup;

/// Vendors and menus behind one seam, created once at startup (same B12
/// rule): fixtures on a demo build, the live catalog on a configured one.
CatalogRepository _catalogRepository = const FakeCatalogRepository();

/// Dish search, same rule: fixtures on a demo build, search_dishes (0078) on a
/// configured one.
DishSearchRepository _dishSearch = const FakeDishSearchRepository();

/// Orders behind one seam, created once at startup (same B12 rule):
/// fixtures on a demo build, the live orders on a configured one (set once
/// the client is up). Placing an order replaces the fixture in-flight order.
OrdersRepository _ordersRepository = InMemoryOrdersRepository();

/// How an address is saved and where the device is, for the address screen.
/// Both stay null on a demo build, which has no backend to save an address to.
OrderPlacement? _orderPlacement;

/// Public client values passed at build time (`--dart-define`). The
/// publishable key is safe in an app; the service-role key is never
/// used here. Both empty means a demo build.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);

/// Order status push: this phone's token and the taps. Null on a demo build
/// and when push cannot start, and every screen then works without it.
PushService? _push;

final _navigatorKey = GlobalKey<NavigatorState>();

/// The server's price for a configured line (flow 1.4). Null on a demo build,
/// where the item page shows the menu's own price.
ItemPricing? _itemPricing;

/// Saved addresses behind one seam (B12 rule): fixtures on a demo build.
AddressRepository _addressRepository = addressRepository(configured: false);

/// Settings and profile behind one seam, created once at startup (B12 rule).
SettingsRepository _settingsRepository = settingsRepository(
  configured: false,
  push: null,
);

/// Real sign-in on a configured build; null keeps the demo gateway.
/// Set once at startup (same B12 composition-root rule).
AuthGateway? _authGateway;

/// A session stored from an earlier launch; null when signed out. The
/// app opens on home with it instead of the login screen.
RestoredSession? _restoredSession;

/// Startup timing, console only. The splash hang is a startup question, so
/// each step of main() reports the milliseconds it took to reach. Nothing here
/// reaches the screen.
void _startupTick(Stopwatch clock, String step) {
  debugPrint('startup: ${clock.elapsedMilliseconds} ms at $step');
}

void main() async {
  final startupClock = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase is not the app: if it will not start, the app still has to. A
  // throw here used to end main() before runApp was reached, and the phone sat
  // on the launch mark with no error and no screen.
  var crashReporting = true;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error, stack) {
    crashReporting = false;
    debugPrint(
      'startup: Firebase did not start, carrying on without crash reporting: '
      '$error\n$stack',
    );
  }
  if (crashReporting) {
    // Uncaught Dart errors go to Crashlytics, release builds only, so a dev run
    // never fills the dashboard (docs/crashlytics.md). The key is the only thing
    // sent about the build: test, live and demo builds share one Firebase app.
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
      kReleaseMode,
    );
  }
  if (crashReporting && kReleaseMode) {
    FirebaseCrashlytics.instance.setCustomKey(
      'backend',
      _supabaseUrl.isEmpty ? 'demo' : 'live',
    );
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    };
    WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    // a read the orders feature had to swallow still reaches the dashboard:
    // the tracking screen keeps its status and loses only the sentence, and a
    // backend that never got the estimate migration is a fault to see, not a
    // line that quietly never appears
    OrdersDiagnostics.reporter = (error, stack, reason) {
      FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        reason: reason,
        fatal: false,
      );
    };
  }
  if (_supabaseUrl.isNotEmpty && _supabasePublishableKey.isNotEmpty) {
    try {
      final gateway = await SupabaseAuthBackend.connect(
        url: _supabaseUrl,
        publishableKey: _supabasePublishableKey,
      );
      _startupTick(startupClock, 'auth client');
      _authGateway = gateway;
      _restoredSession = gateway.restoredSession;
      // the client is up: orders read and place on the backend, behind the
      // same seams the demo build fills with fixtures
      final ordersGateway = SupabaseOrdersGateway.initialized();
      final placement = SupabaseOrderPlacement(ordersGateway);
      _ordersRepository = SupabaseOrdersRepository(
        ordersGateway,
        placement,
        // the tracking screen watches the customer's own order (0038)
        live: SupabaseOrderLiveUpdates.initialized(),
      );
      _orderPlacement = placement;
      // vendors and menus come from the backend, not fixtures
      _catalogRepository = SupabaseCatalogRepository(
        SupabaseCatalogGateway.initialized(),
      );
      // an item's choices are priced by the server, never by the app
      _itemPricing = SupabaseItemPricing.initialized();
      _dishSearch = SupabaseDishSearchRepository.initialized();
      // the cart starts empty and is kept on the device; prices come from
      // the live menu each launch
      final cart = PersistentCartRepository(store: PrefsCartStore());
      await cart.restore(_catalogRepository);
      _startupTick(startupClock, 'cart restored');
      _cartRepository = cart;
      // a promo code is priced by the backend, never on the device
      _promoRepository = SupabasePromoRepository.initialized();
      // the area the app serves is a setting (0054), not app copy
      _serviceArea = await readServiceArea(ordersGateway);
      _startupTick(startupClock, 'service area');
      // the number behind the order screens' Call and WhatsApp controls
      _supportContacts = await readSupportContacts(ordersGateway);
      _startupTick(startupClock, 'support contacts');
      // how many vendors Order again may put back in the cart
      _reorderLimits = await readReorderLimits(ordersGateway);
      _startupTick(startupClock, 'reorder limits');
      // the free-cancel window checkout promises (setting, never a constant)
      _checkoutPolicy = await readCheckoutPolicy(ordersGateway);
      _startupTick(startupClock, 'checkout policy');
      _offerPopup = OfferPopupViewModel(
        SupabaseOfferRepository.initialized(),
        seen: PrefsSeenOffers(),
      );
      // the rider home is hosted in the same PushHost (0130, 0133)
      _push = riderPush = PushService(
        gateway: FirebasePushGateway(),
        registry: SupabaseDeviceTokenRegistry.initialized(),
        platform: defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        locale: pushLocaleCode,
      );
      _settingsRepository = settingsRepository(configured: true, push: _push);
      _addressRepository = addressRepository(configured: true);
      connectRider();
      // the switch that decides whether the Account section offers the
      // become-a-rider row at all (0204); off unless the backend says so
      riderSelfSignup = await readRiderSelfSignup(ordersGateway);
      _startupTick(startupClock, 'rider self signup');
      riderOpenLink = await riderDialer();
    } on Exception {
      // a wrong URL or an offline start must not blank the app: every
      // sign-in then fails with the normal "didn't go through" line
      _authGateway = const UnavailableAuthGateway();
    }
  }
  await loadSavedLanguage();
  _startupTick(startupClock, 'saved language');
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _startupTick(startupClock, 'first frame');
  });
  runApp(const MarketakApp());
}

/// The area the app serves, as the backend names it in each language (0054).
/// Null on a build with no backend, or when the backend names neither place:
/// checkout then draws no area line rather than one the app made up.
ServiceArea? _serviceArea;

/// How many vendors Order again may restore (setting
/// multi_vendor_cart_enabled and max_vendors_per_cart, read at start). One
/// vendor on a build with no backend, which is what place_order accepts.
ReorderLimits _reorderLimits = ReorderLimits.oneVendor;

CheckoutPolicy _checkoutPolicy = CheckoutPolicy.unknown;
/// The support number behind the order screens' Call and WhatsApp controls
/// (rules-v1 6.2), read once at start from the dashboard setting. Empty on a
/// build with no backend or with no number set, and those screens then draw no
/// support control rather than a dead one.
SupportContacts _supportContacts = const SupportContacts.none();

/// The order tracking screen, with the one-time push explanation on top.
/// Its two Help controls open `help_whatsapp_number` through the app's one
/// external-link launcher, `riderOpenLink` (order-screen review F1).
Widget _tracking() => PushPromptHost(
  service: _push,
  child: OrderTrackingScreen(
    repository: _ordersRepository,
    onOpenLink: riderOpenLink,
  ),
);

/// A tapped order push opens tracking, which shows the customer's live order.
/// A tapped push. A rider push puts the app on the rider side and keeps the
/// order for the rider home to open, whatever side the app was showing; a
/// customer push opens the tracking screen, as before.
void _openFromPush(PushMessage message) {
  if (message.opensRiderOrder || message.isRiderPool) {
    takeRiderPush(message);
    return;
  }
  // a held bag opens nothing (0314); an announcement has no order to track
  if (message.isRiderHeld || message.isAnnouncement) return;
  _navigatorKey.currentState?.push(AppPageRoute<void>(builder: (_) => _tracking()));
}

/// The customer home, shared by the sign-in path and a restored session.
Widget _home(BuildContext homeContext, {required bool isGuest}) => customerHome(
  homeContext,
  isGuest: isGuest,
  w: CustomerHomeWiring(
    catalog: _catalogRepository,
    dishSearch: _dishSearch,
    orders: _ordersRepository,
    cart: _cartRepository,
    itemPricing: _itemPricing,
    settings: _settingsRepository,
    addresses: _addressRepository,
    login: _login,
    tracking: _tracking,
    promo: _promoRepository,
    reorderLimits: _reorderLimits,
    onOpenOrder: _openFromPush,
    push: _push,
    offerPopup: _offerPopup,
    orderPlacement: _orderPlacement,
    serviceArea: _serviceArea,
    support: _supportContacts,
    checkoutPolicy: _checkoutPolicy,
    // the app's one external-link launcher; null on a build with no dialler
    onOpenLink: riderOpenLink,
  ),
);

/// Login/signup; both outcomes go through the role gate.
Widget _login() {
  return LoginScreen(
    viewModel: LoginViewModel(gateway: _authGateway),
    onOpenTerms: (context) => openLegal(context, LegalDocument.terms),
    onOpenPrivacy: (context) => openLegal(context, LegalDocument.privacy),
    onContinue: (context, outcome) {
      // Ali 52467270: guests browse freely; Orders/Profile show a
      // sign-in prompt and every cart entry routes here first.
      final isGuest = outcome == LoginOutcome.guest;
      Navigator.of(context).pushReplacement(
        AppPageRoute<void>(
          // fixture repository until the backend lands (perf audit 6:
          // injected at the composition root, never a hidden default)
          builder: (_) => _afterSignIn(isGuest: isGuest, fresh: true),
        ),
      );
    },
  );
}

/// Home for a stored session, login otherwise.
/// After sign-in the role gate picks the rider or the customer home.
Widget _afterSignIn({required bool isGuest, bool fresh = false}) =>
    afterSignIn(isGuest, fresh, _home, _settingsRepository, _login);

Widget _start() {
  final restored = _restoredSession;
  if (restored == null) return _login();
  return _afterSignIn(isGuest: restored.isGuest);
}

class MarketakApp extends StatelessWidget {
  const MarketakApp({super.key, this.locale, this.theme});

  /// Test hook; null uses the device locale.
  final Locale? locale;

  /// Test hook so previews render with real brand fonts; null uses the
  /// brand light theme.
  final ThemeData? theme;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale?>(
      valueListenable: appLocale,
      builder: (context, chosen, _) => _app(chosen ?? locale),
    );
  }

  Widget _app(Locale? activeLocale) {
    return MaterialApp(
      locale: activeLocale,
      navigatorKey: _navigatorKey,
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      theme: theme ?? AppTheme.light(),
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        ...AuthLocalizations.localizationsDelegates,
        ...CatalogLocalizations.localizationsDelegates,
        ...OrdersLocalizations.localizationsDelegates,
        ...CartLocalizations.localizationsDelegates,
        ...LocationLocalizations.localizationsDelegates,
        ...NotificationsLocalizations.localizationsDelegates,
        ...SettingsLocalizations.localizationsDelegates,
        ...ProfileLocalizations.localizationsDelegates,
        ...riderLocalizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: SplashScreen(destination: _start()),
    );
  }
}
