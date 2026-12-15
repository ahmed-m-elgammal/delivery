import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_profile_screen.dart';

import 'fake_account.dart';
import 'fake_orders.dart';
import 'fake_shift.dart';

/// The profile screen a frame test pumps: the account seam with a running shift
/// behind the pill, and the orders read the log-out check asks.
///
/// Its own file because the frames test sits at the 350-line cap (AGENTS.md
/// rule 4) and this builder carries no state with it.
Widget profileFrame(
  FakeAccount a, {
  RiderOrdersRepository? orders,
  bool call = false,
  String? version = '1.4.0',
}) => RiderProfileScreen(
  services: RiderAccountServices(
    account: a,
    shifts: FakeShifts(),
    onLanguageSelected: (_) async {},
    support: RiderSupport(phone: call ? '+20100' : null),
    onCall: call ? (_) {} : null,
    onOpenLink: (_) {},
    versionLabel: version,
  ),
  orders: orders ?? FakeOrders([payload([], hasActivePart: false)]),
  onSignOut: () {},
);
