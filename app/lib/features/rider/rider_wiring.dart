import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';

/// Where the rider role is read, set once at startup (B12 rule). Null on a demo
/// build, which has no roles: every account then opens the customer home.
RiderAccessRepository? riderAccess;

/// Reads the rider role from the backend, once the client is up (startup).
void connectRider() => riderAccess = CachedRiderAccess.initialized();

/// The rider module's text, for the app's localization delegates.
const riderLocalizationsDelegates = RiderLocalizations.localizationsDelegates;

/// Test hook for the role gate; production sets [riderAccess] once in main.
@visibleForTesting
void useRiderAccess(RiderAccessRepository? access) => riderAccess = access;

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
