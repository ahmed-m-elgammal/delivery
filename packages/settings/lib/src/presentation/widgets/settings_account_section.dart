import 'package:material_ui/material_ui.dart';

import '../../../l10n/settings_localizations.dart';
import 'settings_icon_badge.dart';
import 'settings_row.dart';
import 'settings_section.dart';

/// The Account group on the Profile screen: Order history first, then the
/// saved addresses, the profile editor, whatever the app adds, and sign out
/// (Ali 123035249).
///
/// It is its own widget so the screen file stays inside the 350-line cap
/// (AGENTS.md rule 4); it reads its own copy from [SettingsLocalizations], the
/// way the footer and the legal section do.
class SettingsAccountSection extends StatelessWidget {
  const SettingsAccountSection({
    this.orderSubtitle,
    this.onOrderHistory,
    this.onSavedAddresses,
    this.onEditProfile,
    this.onSignOut,
    this.extraRows = const [],
    this.busy = false,
    super.key,
  });

  /// "Last order: 3 days ago", or null when the date is not known and the row
  /// should say nothing about it.
  final String? orderSubtitle;

  /// Each callback that is null drops its row.
  final VoidCallback? onOrderHistory;
  final VoidCallback? onSavedAddresses;
  final VoidCallback? onEditProfile;
  final VoidCallback? onSignOut;

  /// Rows the app adds above sign out (the rider mode row).
  final List<Widget> extraRows;

  /// While a settings write is in flight the rows do not take a second tap.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = SettingsLocalizations.of(context);
    final onOrderHistory = this.onOrderHistory;
    final onSavedAddresses = this.onSavedAddresses;
    final onEditProfile = this.onEditProfile;
    final onSignOut = this.onSignOut;
    return SettingsSection(
      title: l10n.accountSection,
      rows: [
        if (onOrderHistory != null)
          SettingsRow(
            leading: const SettingsIconBadge(icon: Icons.receipt_long_rounded),
            title: l10n.orderHistoryLabel,
            hint: orderSubtitle,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOrderHistory,
          ),
        if (onSavedAddresses != null)
          SettingsRow(
            leading: const SettingsIconBadge(icon: Icons.location_on_rounded),
            title: l10n.savedAddressesLabel,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onSavedAddresses,
          ),
        if (onEditProfile != null)
          SettingsRow(
            leading: const SettingsIconBadge(icon: Icons.edit_rounded),
            title: l10n.editProfileLabel,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: busy ? null : onEditProfile,
          ),
        ...extraRows,
        if (onSignOut != null)
          SettingsRow(
            leading: const SettingsIconBadge(icon: Icons.logout_rounded),
            title: l10n.signOutLabel,
            onTap: busy ? null : onSignOut,
          ),
      ],
    );
  }
}
