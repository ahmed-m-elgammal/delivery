import 'package:material_ui/material_ui.dart';

import '../../l10n/rider_localizations.dart';
import 'rider_account_row.dart';
import 'rider_section.dart';

/// The end of the account screen: the two things that change the session.
///
/// Log out is a plain row with its own icon; the deletion request keeps the
/// error colour and its own word, so it is never mistaken for the row above it.
/// A deletion already asked for replaces the request with a line that says so,
/// rather than leaving a control that would send a second one.
class RiderProfileFooter extends StatelessWidget {
  const RiderProfileFooter({
    required this.onLogOut,
    required this.onDelete,
    required this.deletionRequested,
    super.key,
  });

  final VoidCallback onLogOut;
  final VoidCallback onDelete;
  final bool deletionRequested;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return RiderSection(
      title: l10n.riderSectionAccount,
      icon: Icons.person_outline_rounded,
      rows: [
        RiderAccountRow(
          icon: Icons.logout_rounded,
          label: l10n.riderLogOut,
          onTap: onLogOut,
        ),
        if (deletionRequested)
          RiderAccountRow(
            icon: Icons.check_circle_outline_rounded,
            label: l10n.riderDeleteRowSent,
          )
        else
          RiderAccountRow(
            icon: Icons.delete_outline_rounded,
            label: l10n.riderDeleteRow,
            destructive: true,
            onTap: onDelete,
          ),
      ],
    );
  }
}
