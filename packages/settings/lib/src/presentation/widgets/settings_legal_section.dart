import 'package:material_ui/material_ui.dart';

import '../../../l10n/settings_localizations.dart';
import 'settings_row.dart';
import 'settings_section.dart';

/// The Terms of Service and Privacy Policy rows, as one section.
///
/// It lives on its own so the same two rows can appear in more than one place:
/// the Profile and Settings screen, and the guest Profile tab, which is a
/// sign-in prompt instead of that screen (App Store review 1: the policy has
/// to be findable from inside the app, signed in or not).
///
/// Each row appears only when its callback exists, so a preview or a test with
/// no legal screen behind it draws nothing rather than a row that opens
/// nothing.
class SettingsLegalSection extends StatelessWidget {
  const SettingsLegalSection({this.onOpenTerms, this.onOpenPrivacy, super.key});

  /// Opens the bundled Terms of Service. Null hides the row.
  final VoidCallback? onOpenTerms;

  /// Opens the bundled Privacy Policy. Null hides the row.
  final VoidCallback? onOpenPrivacy;

  @override
  Widget build(BuildContext context) {
    // before the lookup: an instance with nothing to show needs no settings
    // localizations, and a preview or a test that passes none must not crash
    if (onOpenTerms == null && onOpenPrivacy == null) {
      return const SizedBox.shrink();
    }
    final l10n = SettingsLocalizations.of(context);
    return SettingsSection(
      title: l10n.legalSection,
      rows: [
        if (onOpenTerms != null)
          SettingsRow(
            title: l10n.termsLabel,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenTerms,
          ),
        if (onOpenPrivacy != null)
          SettingsRow(
            title: l10n.privacyLabel,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenPrivacy,
          ),
      ],
    );
  }
}
