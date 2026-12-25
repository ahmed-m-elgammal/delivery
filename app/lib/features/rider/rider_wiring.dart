import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notifications/notifications.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';

import 'rider_account_wiring.dart';
import 'rider_geolocator.dart';
import 'rider_push_line.dart';

/// Where the rider role is read, set once at startup (B12 rule). Null on a demo
/// build, which has no roles: every account then opens the customer home.
RiderAccessRepository? riderAccess;

/// The side an approved rider chose to open, kept per account on this device.
/// A rider is a customer on the same phone: without this, the only way to shop
/// was to sign out, and signing back in put them straight back on the rider
/// side. The gate reads it before it routes; the two rows that switch sides
/// write it.
RiderSideChoice riderSide = RiderSideChoice.initialized();

/// Test hook: a side choice with a known answer. Production sets [riderSide]
/// once, at declaration.
@visibleForTesting
void useRiderSide(RiderSideChoice choice) => riderSide = choice;

/// The last role answer, true only for a confirmed approved rider. The
/// customer's rider row shows on it, so the row cannot appear for an account
/// the gate would not route to the rider home.
final riderApproved = ValueNotifier<bool>(false);

/// Clears the role answer this session holds, so a rider who signs out does not
/// leave the rider row drawn for whoever signs in next on this phone. It is the
/// session copy only: the gate's resolve writes this notifier again on every
/// launch, and the per-account answer kept in preferences is keyed by user id
/// and deliberately left alone.
void clearRiderRole() => riderApproved.value = false;

/// Where the customer asks to become a rider, set with [riderAccess]. Null on a
/// demo build, which has no backend to ask through: the request row in the
/// Account section is not drawn there.
RiderRequestRepository? riderRequests;

/// Whether the Account section draws the "become a rider" row at all: the
/// `rider_self_signup_enabled` setting (0204), read once at startup and off
/// unless the backend says otherwise.
///
/// The switch is server-side so Ali can open the row for a review window and
/// close it again with no release (AGENTS.md rule 5). It hides the door, not the
/// lock: an access code still redeems while it is off, because the code is what
/// decides who becomes a rider.
bool riderSelfSignup = false;

/// Test hook: a known answer for the switch. Production sets [riderSelfSignup]
/// once, at declaration and again from the settings read in main().
@visibleForTesting
void useRiderSelfSignup(bool enabled) => riderSelfSignup = enabled;

/// Where the rider's orders are read, set with [riderAccess]. The home only
/// builds behind the role gate, so a build without it never reads orders.
RiderOrdersRepository? riderOrders;

/// This phone's push, set with [riderAccess]. Null on a demo build, which has
/// no backend to send one.
///
/// The rider home is hosted in the same PushHost the customer home is, so a
/// push that arrives while the app is open says its line on the rider's screen
/// too: a rider mid-delivery is the one with the app open, and the second bag
/// of a mixed cart (0130, 0133) reaches him only through this.
PushService? riderPush;

/// The push that opened the app, handed to the rider home so it can say why it
/// is on screen. The home clears it once it has said it.
final riderPushedOnOpen = ValueNotifier<PushMessage?>(null);

/// The bag a tapped rider push named, kept until the rider home has that card
/// and opens it. A tap can land while the app is on the customer side, where
/// there is no rider home yet to open anything.
final riderFocusPartId = ValueNotifier<String?>(null);

/// The order a tapped pool push named. He does not own it yet, so the home
/// looks for it in the pool: found, the card is marked; gone, the screen says
/// another rider took it instead of showing nothing.
final riderFocusPoolOrder = ValueNotifier<String?>(null);

/// A tap on a rider push, wherever it landed: the side goes to rider and the
/// order it names is kept for the rider home, so the tap reaches the order
/// instead of the customer screen. Covers 0133's second bag and both of 0149's
/// steps. [side] and [order] are test seams; production uses the two above.
void takeRiderPush(
  PushMessage message, {
  RiderSideChoice? side,
  ValueNotifier<String?>? order,
}) {
  (side ?? riderSide).choose(RiderSide.rider);
  if (message.isRiderPool) {
    // the pool card is not one of his own, so it is named by order, not by bag
    riderFocusPoolOrder.value = message.orderId;
  } else {
    (order ?? riderFocusPartId).value = message.partId;
  }
  riderPushedOnOpen.value = message;
}

/// The last message said this session, as `type:order:step`. A gateway that
/// answers takeInitialMessage twice, or a rider home that remounts, must not
/// say the same line again; a different bag still says its own, and so does the
/// next step of an order the rider is also a customer on.
String? _saidPush;

/// The open pool a rider claims from (0109). Null: assigned deliveries only.
RiderPoolRepository? riderPool;

/// Sends the rider's position while they are online (0176), so the pool can
/// sort by distance and the dispatch board can count riders. Null on a build
/// without a backend: nothing reports, and the pool keeps its ready-time order.
RiderLocationReporter? riderLocation;

/// Takes a rider's next step on an order, set with [riderOrders].
RiderOrderActions? riderActions;

/// Where the rider's own money is read, set with [riderAccess]. Null on a build
/// without a backend: the orders screen then keeps its single list and shows no
/// Done tab, because a tab that cannot read its figures leads nowhere.
RiderStatementRepository? riderStatement;

/// Where the rider's finished deliveries are read, set with [riderAccess]. Null
/// on a build without a backend: the home then shows two tabs instead of a
/// history that cannot load.
RiderHistoryRepository? riderHistory;

/// Opens a phone link. Null until a launcher is approved for the app, which
/// leaves the rider's call buttons off.
void Function(Uri link)? riderOpenLink;

/// Opens the phone's dialler for a rider's call buttons.
///
/// Null when the device has nothing that takes a `tel:` link, which hides the
/// buttons instead of leaving two that do nothing when a rider is standing in a
/// shop trying to reach the customer. The Android manifest declares the DIAL
/// query, without which package visibility makes this answer false on the
/// platform the riders use (app/test/android_call_query_test.dart holds it).
Future<void Function(Uri)?> riderDialer() async {
  try {
    if (!await canLaunchUrl(Uri.parse('tel:'))) return null;
  } on Exception {
    return null;
  }
  return (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Reads the rider role, orders and order steps from the backend, once the
/// client is up.
void connectRider() {
  riderAccess = CachedRiderAccess.initialized();
  riderRequests = SupabaseRiderRequest.initialized();
  riderOrders = SupabaseRiderOrders.initialized();
  riderActions = SupabaseRiderOrderActions.initialized();
  riderStatement = SupabaseRiderStatement.initialized();
  riderHistory = SupabaseRiderHistory.initialized();
  riderPool = SupabaseRiderPool.initialized();
  riderLocation = RiderLocationReporter(
    reports: SupabaseRiderLocation.initialized(),
    device: const GeolocatorRiderPositions(),
  );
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
  RiderAccountRepository? account,
  RiderStatementRepository? statement,
  RiderHistoryRepository? history,
  RiderPoolRepository? pool,
  RiderShiftRepository? shifts,
  RiderRequestRepository? requests,
}) {
  riderAccess = access;
  riderOrders = orders;
  riderActions = actions;
  riderStatement = statement;
  riderHistory = history;
  riderPool = pool;
  riderRequests = requests;
  riderOpenLink = openLink;
  riderAccountOverride = account;
  riderShiftOverride = shifts;
  resetRiderAccountServices();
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
  side: riderSide,
  // the same notifier the two profile rows read: a code redeemed while the app
  // is open sets it, and the gate follows, so the row's first tap crosses
  roleUpdates: riderApproved,
  onResolved: (approved) => riderApproved.value = approved,
  customerHome: (context) => home(context, isGuest: isGuest),
  riderHome: (context) => PushHost(
    service: riderPush,
    onOpenOrder: (message) {
      final key =
          '${message.type}:${message.orderId ?? ''}:${message.statusCode ?? ''}';
      if (key == _saidPush) return;
      _saidPush = key;
      takeRiderPush(message);
    },
    child: PushPromptHost(
      service: riderPush,
      // the rider side asks for the permission in its own words: a rider who
      // only ever opened this side was never asked, so no token was ever
      // registered and a second bag on his order could not reach him
      audience: PushAudience.rider,
      child: RiderPushLine(
        pushed: riderPushedOnOpen,
        child: RiderLocationScope(
          gate: const GeolocatorRiderPermission(),
          reporter: riderLocation,
          child: RiderHomeScreen(
            orders: riderOrders ?? const _NoRiderOrders(),
            actions: riderActions,
            services: riderAccountServices(settings),
            statements: riderStatement,
            history: riderHistory,
            pool: riderPool,
            pushPart: riderFocusPartId,
            pushPoolOrder: riderFocusPoolOrder,
            links: RiderOrderLinks(
              call: riderOpenLink == null
                  ? null
                  : (phone) => riderOpenLink!(Uri(scheme: 'tel', path: phone)),
              // A map link does not ride on the dialler probe: a phone with no
              // dialler is still a phone with a maps app, and an https link
              // always has a handler. No probe, because the one that answers
              // false for tel: would take the rider's route away for no reason.
              open: (link) =>
                  launchUrl(link, mode: LaunchMode.externalApplication),
            ),
            // the gate is listening: choosing the customer side puts the customer
            // home in place of this one, with no relaunch and nothing to pop
            onShopAsCustomer: () => riderSide.choose(RiderSide.customer),
            onSignOut: () async {
              await settings.signOut();
              clearRiderRole();
              if (!context.mounted) return;
              await Navigator.of(context).pushAndRemoveUntil(
                AppPageRoute<void>(builder: (_) => login()),
                (_) => false,
              );
            },
          ),
        ),
      ),
    ),
  ),
);

/// A rider home reached without a backend answers as a non-rider would.
class _NoRiderOrders implements RiderOrdersRepository {
  const _NoRiderOrders();

  @override
  Future<RiderOrdersSnapshot> load() =>
      Future.error(const NotARiderException());
}
