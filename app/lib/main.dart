import 'package:auth/auth.dart';
import 'package:catalog/catalog.dart';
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
import 'package:promo/promo.dart';
import 'package:balance/balance.dart';
import 'package:profile/profile.dart';
import 'package:settings/settings.dart';

import 'features/legal/legal_wiring.dart';
import 'features/profile/profile_wiring.dart';
import 'features/rider/rider_self_signup.dart';
import 'features/rider/rider_wiring.dart';
import 'features/splash/splash_screen.dart';
import 'firebase_options.dart';
import 'features/customer/home_wiring.dart';
import 'features/wiring/app_state.dart';
import 'features/customer/checkout_policy.dart';
import 'features/customer/reorder_limits.dart';
import 'features/checkout/service_area.dart';
import 'features/support_wiring.dart';
import 'l10n/app_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Uncaught Dart errors go to Crashlytics, release builds only, so a dev run
  // never fills the dashboard (docs/crashlytics.md). The key is the only thing
  // sent about the build: test, live and demo builds share one Firebase app.
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
    kReleaseMode,
  );
  if (kReleaseMode) {
    FirebaseCrashlytics.instance.setCustomKey(
      'backend',
      appSupabaseUrl.isEmpty ? 'demo' : 'live',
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
  if (appSupabaseUrl.isNotEmpty && appSupabasePublishableKey.isNotEmpty) {
    try {
      final gateway = await SupabaseAuthBackend.connect(
        url: appSupabaseUrl,
        publishableKey: appSupabasePublishableKey,
      );
      appAuthGateway = gateway;
      appRestoredSession = gateway.restoredSession;
      // the client is up: orders read and place on the backend, behind the
      // same seams the demo build fills with fixtures
      final ordersGateway = SupabaseOrdersGateway.initialized();
      final placement = SupabaseOrderPlacement(ordersGateway);
      appOrdersRepository = SupabaseOrdersRepository(
        ordersGateway,
        placement,
        // the tracking screen watches the customer's own order (0038)
        live: SupabaseOrderLiveUpdates.initialized(),
      );
      appOrderPlacement = placement;
      // vendors and menus come from the backend, not fixtures
      appCatalogRepository = SupabaseCatalogRepository(
        SupabaseCatalogGateway.initialized(),
      );
      // an item's choices are priced by the server, never by the app
      appItemPricing = SupabaseItemPricing.initialized();
      appDishSearch = SupabaseDishSearchRepository.initialized();
      // the cart starts empty and is kept on the device; prices come from
      // the live menu each launch
      final cart = PersistentCartRepository(store: PrefsCartStore());
      await cart.restore(appCatalogRepository);
      appCartRepository = cart;
      // a promo code is priced by the backend, never on the device
      appPromoRepository = SupabasePromoRepository.initialized();
      // the area the app serves is a setting (0054), not app copy
      _serviceArea = await readServiceArea(ordersGateway);
      // the number behind the order screens' Call and WhatsApp controls
      _supportContacts = await readSupportContacts(ordersGateway);
      // how many vendors Order again may put back in the cart
      _reorderLimits = await readReorderLimits(ordersGateway);
      // the free-cancel window checkout promises (setting, never a constant)
      _checkoutPolicy = await readCheckoutPolicy(ordersGateway);
      appOfferPopup = OfferPopupViewModel(
        SupabaseOfferRepository.initialized(),
        seen: PrefsSeenOffers(),
      );
      // the rider home is hosted in the same PushHost (0130, 0133)
      appPush = riderPush = PushService(
        gateway: FirebasePushGateway(),
        registry: SupabaseDeviceTokenRegistry.initialized(),
        platform: defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      );
      appSettingsRepository = settingsRepository(configured: true, push: appPush);
      appAddressRepository = addressRepository(configured: true);
      appBalanceRepository = balanceRepository(configured: true);
      connectRider();
      // the switch that decides whether the Account section offers the
      // become-a-rider row at all (0204); off unless the backend says so
      riderSelfSignup = await readRiderSelfSignup(ordersGateway);
      riderOpenLink = await riderDialer();
    } on Exception {
      // a wrong URL or an offline start must not blank the app: every
      // sign-in then fails with the normal "didn't go through" line
      appAuthGateway = const UnavailableAuthGateway();
    }
  }
  await loadSavedLanguage();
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
  service: appPush,
  child: OrderTrackingScreen(
    repository: appOrdersRepository,
    onOpenLink: riderOpenLink,
  ),
);

/// A tapped order push opens tracking, which shows the customer's live order.
/// A tapped push. A rider push puts the app on the rider side and keeps the
/// order for the rider home to open, whatever side the app was showing; a
/// customer push opens the tracking screen, as before.
void _openFromPush(PushMessage message) {
  if (message.isWalletCredit || message.isWalletRefundReturned) {
    // money landed in his balance: the screen opens with the way back out to
    // his Vodafone Cash at the top, which is the whole point of telling him
    appNavigatorKey.currentState?.push(
      AppPageRoute<void>(
        builder: (_) => BalanceScreen(repository: appBalanceRepository),
      ),
    );
    return;
  }
  if (message.opensRiderOrder) {
    takeRiderPush(message);
    return;
  }
  appNavigatorKey.currentState?.push(
    AppPageRoute<void>(builder: (_) => _tracking()),
  );
}

/// The customer home, shared by the sign-in path and a restored session.
Widget _home(BuildContext homeContext, {required bool isGuest}) => customerHome(
  homeContext,
  isGuest: isGuest,
  w: CustomerHomeWiring(
    catalog: appCatalogRepository,
    dishSearch: appDishSearch,
    orders: appOrdersRepository,
    cart: appCartRepository,
    itemPricing: appItemPricing,
    settings: appSettingsRepository,
    addresses: appAddressRepository,
    balance: appBalanceRepository,
    login: _login,
    tracking: _tracking,
    promo: appPromoRepository,
    reorderLimits: _reorderLimits,
    onOpenOrder: _openFromPush,
    push: appPush,
    offerPopup: appOfferPopup,
    orderPlacement: appOrderPlacement,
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
    viewModel: LoginViewModel(gateway: appAuthGateway),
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
    afterSignIn(isGuest, fresh, _home, appSettingsRepository, _login);

Widget _start() {
  final restored = appRestoredSession;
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
      navigatorKey: appNavigatorKey,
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
        ...BalanceLocalizations.localizationsDelegates,
        ...ProfileLocalizations.localizationsDelegates,
        ...riderLocalizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: SplashScreen(destination: _start()),
    );
  }
}
