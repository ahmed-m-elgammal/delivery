import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';

/// Where the rider role is read, set once at startup (B12 rule). Null on a demo
/// build, which has no roles: every account then opens the customer home.
RiderAccessRepository? riderAccess;

/// Where the rider's orders are read, set with [riderAccess]. The home only
/// builds behind the role gate, so a build without it never reads orders.
RiderOrdersRepository? riderOrders;

/// Takes a rider's next step on an order, set with [riderOrders].
RiderOrderActions? riderActions;

/// Opens a phone link. Null until a launcher is approved for the app, which
/// leaves the rider's call buttons off.
void Function(Uri link)? riderOpenLink;

/// Reads the rider role, orders and order steps from the backend, once the
/// client is up.
void connectRider() {
  riderAccess = CachedRiderAccess.initialized();
  riderOrders = SupabaseRiderOrders.initialized();
  riderActions = SupabaseRiderOrderActions.initialized();
}

/// The rider module's text, for the app's localization delegates.
const riderLocalizationsDelegates = RiderLocalizations.localizationsDelegates;

/// Test hook for the role gate; production sets [riderAccess] once in main.
@visibleForTesting
void useRiderAccess(
  RiderAccessRepository? access, {
  RiderOrdersRepository? orders,
  RiderOrderActions? actions,
  void Function(Uri link)? openLink,
}) {
  riderAccess = access;
  riderOrders = orders;
  riderActions = actions;
  riderOpenLink = openLink;
}

/// The home screen builder the customer path uses.
typedef HomeBuilder = Widget Function(BuildContext, {required bool isGuest});

/// The role gate after sign-in ([fresh]: a sign-in just happened, ask the
/// backend; a restored session may answer from the device): an approved rider opens the rider home, anyone
/// else (guest, customer, revoked rider, a failed check) the customer home.
/// Signing out of the rider home lands on login like the customer's does.
Widget afterSignIn(
  bool isGuest,
  bool fresh,
  HomeBuilder home,
  SettingsRepository settings,
  Widget Function() login,
) => RoleGate(
  access: riderAccess,
  isGuest: isGuest,
  fresh: fresh,
  customerHome: (context) => home(context, isGuest: isGuest),
  riderHome: (context) => RiderHomeScreen(
    orders: riderOrders ?? const _NoRiderOrders(),
    actions: riderActions,
    onCall: riderOpenLink == null
        ? null
        : (phone) => riderOpenLink!(Uri(scheme: 'tel', path: phone)),
    onSignOut: () async {
      await settings.signOut();
      if (!context.mounted) return;
      await Navigator.of(context).pushAndRemoveUntil(
        AppPageRoute<void>(builder: (_) => login()),
        (_) => false,
      );
    },
  ),
);

/// A rider home reached without a backend answers as a non-rider would.
class _NoRiderOrders implements RiderOrdersRepository {
  const _NoRiderOrders();

  @override
  Future<RiderOrdersSnapshot> load() =>
      Future.error(const NotARiderException());
}
