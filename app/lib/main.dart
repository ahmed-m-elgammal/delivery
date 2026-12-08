import 'package:auth/auth.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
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
import 'package:url_launcher/url_launcher.dart';

import 'features/legal/legal_wiring.dart';
import 'features/profile/profile_wiring.dart';
import 'features/rider/rider_wiring.dart';
import 'features/splash/splash_screen.dart';
import 'firebase_options.dart';
import 'features/checkout/pending_promo.dart';
import 'features/checkout/service_area.dart';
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (_supabaseUrl.isNotEmpty && _supabasePublishableKey.isNotEmpty) {
    try {
      final gateway = await SupabaseAuthBackend.connect(
        url: _supabaseUrl,
        publishableKey: _supabasePublishableKey,
      );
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
      _dishSearch = SupabaseDishSearchRepository.initialized();
      // the cart starts empty and is kept on the device; prices come from
      // the live menu each launch
      final cart = PersistentCartRepository(store: PrefsCartStore());
      await cart.restore(_catalogRepository);
      _cartRepository = cart;
      // a promo code is priced by the backend, never on the device
      _promoRepository = SupabasePromoRepository.initialized();
      // the city the app serves is a setting (0054), not app copy
      _serviceAreaCity = await readServiceAreaCity(ordersGateway);
      _offerPopup = OfferPopupViewModel(
        SupabaseOfferRepository.initialized(),
        seen: PrefsSeenOffers(),
      );
      // the rider home is hosted in the same PushHost (0130, 0133)
      _push = riderPush = PushService(
        gateway: FirebasePushGateway(),
        registry: SupabaseDeviceTokenRegistry.initialized(),
        platform: defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      );
      _settingsRepository = settingsRepository(configured: true, push: _push);
      _addressRepository = addressRepository(configured: true);
      connectRider();
      riderOpenLink = await riderDialer();
    } on Exception {
      // a wrong URL or an offline start must not blank the app: every
      // sign-in then fails with the normal "didn't go through" line
      _authGateway = const UnavailableAuthGateway();
    }
  }
  await loadSavedLanguage();
  runApp(const MarketakApp());
}

/// The city the app serves, as the backend names it in each language (0054).
/// Null on a build with no backend, or when the setting is missing: checkout
/// then falls back to its own localized line.
Map<String, String>? _serviceAreaCity;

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
void _openFromPush(PushMessage message) => _navigatorKey.currentState?.push(
  AppPageRoute<void>(builder: (_) => _tracking()),
);

/// Opens the branch's number in the dialer. The vendor page only offers the
/// button when the branch has a phone, so the link always has a number.
Future<void> _callNumber(String phone) async {
  final uri = telUri(phone);
  if (uri == null) return;
  await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
}

/// Opens the branch's number in WhatsApp; the web link opens the app when it
/// is installed and the browser when it is not.
Future<void> _messageNumber(String phone) async {
  final uri = whatsAppUri(phone);
  if (uri == null) return;
  await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
}

/// The customer home, shared by the sign-in path and a restored session.
Widget _home(BuildContext homeContext, {required bool isGuest}) {
  void signIn() =>
      Navigator.of(homeContext)
          .pushReplacement(AppPageRoute<void>(builder: (_) => _login()));
  void trackOrder() =>
      Navigator.of(homeContext)
          .push(AppPageRoute<void>(builder: (_) => _tracking()));
  HomeScreen? homeRef;
  final home = HomeScreen(
    repository: _catalogRepository,
    dishSearchRepository: _dishSearch,
    ordersRepository: _ordersRepository,
    cartRepository: _cartRepository,
    isGuest: isGuest,
    onSignIn: signIn,
    onTrackOrder: trackOrder,
    onApplyPromoCode: (code) => pendingPromoCode.value = code,
    onCall: _callNumber,
    onWhatsApp: _messageNumber,
    addressLoader: () => defaultAddressLine(_addressRepository),
    onOrderAgain: (order) async {
      final result = await ReorderUseCase(
        catalog: _catalogRepository,
        cart: _cartRepository,
      )(order);
      if (!homeContext.mounted) return;
      final l10n = CartLocalizations.of(homeContext);
      if (result.isEmpty) {
        ScaffoldMessenger.of(homeContext)
            .showSnackBar(SnackBar(content: Text(l10n.reorderNothing)));
        return;
      }
      if (result.skipped > 0) {
        ScaffoldMessenger.of(homeContext).showSnackBar(
          SnackBar(content: Text(l10n.reorderSkipped(result.skipped))),
        );
      }
      homeRef?.onViewCart?.call();
    },
    offerPopup: _offerPopup,
    profileTabBuilder: (openOrders) => profileTab(
      repository: _settingsRepository,
      openOrders: openOrders,
      openAddresses: () => Navigator.of(homeContext).push(
        AppPageRoute<void>(
          builder: (_) => SavedAddressesScreen(repository: _addressRepository),
        ),
      ),
      onSignedOut: () {
        // the next person to sign in must not find this cart
        _cartRepository.clear();
        Navigator.of(homeContext).pushAndRemoveUntil(
          AppPageRoute<void>(builder: (_) => _login()),
          (_) => false,
        );
      },
    ),
    onViewCart: () async {
      // Ali 52467270: every cart entry routes guests to
      // sign-in first
      if (isGuest) {
        signIn();
        return;
      }
      final l10n = AppLocalizations.of(homeContext);
      // a configured build shows the address the order goes to
      final addressLine = _orderPlacement == null
          ? l10n.checkoutAddressLine
          : await defaultAddressLine(_addressRepository) ??
                l10n.checkoutNoAddress;
      if (!homeContext.mounted) return;
      Navigator.of(homeContext).push(
        AppPageRoute<void>(
          builder: (cartContext) => CartScreen(
            cartRepository: _cartRepository,
            promoRepository: _promoRepository,
            ordersRepository: _ordersRepository,
            catalog: _catalogRepository,
            quoteSource: _orderPlacement is CartQuoteSource
                ? _orderPlacement as CartQuoteSource
                : null,
            orderPlacement: _orderPlacement,
            locationService: _orderPlacement == null
                ? null
                : const GeolocatorLocationService(),
            initialPromoCode: takePendingPromoCode(),
            addressLine: addressLine,
            etaLine:
                _serviceAreaCity?[Localizations.localeOf(homeContext)
                    .languageCode] ??
                AppLocalizations.of(homeContext).checkoutEtaLine,
            // replace the cart so Back from tracking lands
            // on home, not on an empty cart
            onTrackOrder: () => Navigator.of(
              cartContext,
            ).pushReplacement(AppPageRoute<void>(builder: (_) => _tracking())),
          ),
        ),
      );
    },
  );
  homeRef = home;
  return PushHost(service: _push, onOpenOrder: _openFromPush, child: home);
}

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
