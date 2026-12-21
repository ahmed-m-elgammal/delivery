// The app's composition-root state: the seams created once at startup and
// shared by every screen (B12 - a route builder that creates its own instance
// silently splits view models onto different objects). They live here rather
// than in main.dart so the entry point stays the entry point: startup order in
// one file, the objects it fills in another.
import 'package:auth/auth.dart';
import 'package:balance/balance.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notifications/notifications.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:profile/profile.dart';
import 'package:promo/promo.dart';
import 'package:promo/promo_testing.dart';
import 'package:settings/settings.dart';

import '../profile/profile_wiring.dart';

/// Pre-backend fixture cart, created once at startup (B12: route
/// builders re-run on MediaQuery/locale/theme changes, so creating the
/// instance inside the builder would silently reset the cart and split
/// view models onto different instances).
CartRepository appCartRepository = InMemoryCartRepository.fixture();

/// Promo pricing, created once at startup (same B12 composition-root rule
/// as the cart): the backend on a configured build, fixtures on a demo one.
PromoRepository appPromoRepository = const FakePromoRepository();

/// The newest live offer for the home popup, shown once per offer on this
/// device (same
/// B12 rule). Null on a demo build, which has no backend to read offers from.
OfferPopupViewModel? appOfferPopup;

/// Vendors and menus behind one seam, created once at startup (same B12
/// rule): fixtures on a demo build, the live catalog on a configured one.
CatalogRepository appCatalogRepository = const FakeCatalogRepository();

/// Dish search, same rule: fixtures on a demo build, search_dishes (0078) on a
/// configured one.
DishSearchRepository appDishSearch = const FakeDishSearchRepository();

/// Orders behind one seam, created once at startup (same B12 rule):
/// fixtures on a demo build, the live orders on a configured one (set once
/// the client is up). Placing an order replaces the fixture in-flight order.
OrdersRepository appOrdersRepository = InMemoryOrdersRepository();

/// How an address is saved and where the device is, for the address screen.
/// Both stay null on a demo build, which has no backend to save an address to.
OrderPlacement? appOrderPlacement;

/// Public client values passed at build time (`--dart-define`). The
/// publishable key is safe in an app; the service-role key is never
/// used here. Both empty means a demo build.
const appSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
const appSupabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);

/// Order status push: this phone's token and the taps. Null on a demo build
/// and when push cannot start, and every screen then works without it.
PushService? appPush;

final appNavigatorKey = GlobalKey<NavigatorState>();

/// The server's price for a configured line (flow 1.4). Null on a demo build,
/// where the item page shows the menu's own price.
ItemPricing? appItemPricing;

/// Saved addresses behind one seam (B12 rule): fixtures on a demo build.
AddressRepository appAddressRepository = addressRepository(configured: false);
BalanceRepository appBalanceRepository = balanceRepository(configured: false);

/// Settings and profile behind one seam, created once at startup (B12 rule).
SettingsRepository appSettingsRepository = settingsRepository(
  configured: false,
  push: null,
);

/// Real sign-in on a configured build; null keeps the demo gateway.
/// Set once at startup (same B12 composition-root rule).
AuthGateway? appAuthGateway;

/// A session stored from an earlier launch; null when signed out. The
/// app opens on home with it instead of the login screen.
RestoredSession? appRestoredSession;

