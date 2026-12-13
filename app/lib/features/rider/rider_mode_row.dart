import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:settings/settings.dart';

import 'rider_wiring.dart';

/// The rider row in the customer's Account section: the door back to the rider
/// app.
///
/// It exists only for an account the role read called an approved rider, so a
/// customer never sees it. Tapping it moves the gate, which puts the rider home
/// in place without a relaunch.
///
/// It is a row with a chevron, not a switch. A switch here could only ever read
/// off: the moment it turned on, this screen would be replaced by the rider
/// home, so its on state would never be on screen. A control that shows state
/// it can never show is worse than a door that says where it goes, and the
/// other rows in this section (saved addresses, order history) are doors too.
class RiderModeRow extends StatelessWidget {
  const RiderModeRow({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: riderApproved,
      builder: (context, approved, _) {
        if (!approved) return const SizedBox.shrink();
        final l10n = RiderLocalizations.of(context);
        return SettingsRow(
          // every row on this screen carries one, and this row is built here
          // rather than in the settings module, so the icon comes from here
          leading: const SettingsIconBadge(icon: Icons.two_wheeler_rounded),
          title: l10n.riderModeLabel,
          hint: l10n.riderModeHint,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => riderSide.choose(RiderSide.rider),
        );
      },
    );
  }
}
