import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// Plain text buttons with an icon: log out, the deletion request (or the line
/// saying one is in) and the version. No boxes, so they do not compete with
/// the rows above.
class RiderProfileFooter extends StatelessWidget {
  const RiderProfileFooter({
    required this.onLogOut,
    required this.onDelete,
    required this.deletionRequested,
    this.versionLabel,
    super.key,
  });

  final VoidCallback onLogOut;
  final VoidCallback onDelete;
  final bool deletionRequested;
  final String? versionLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final theme = Theme.of(context);
    final version = versionLabel;
    return Column(
      children: [
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: l10n.riderLogOut,
          kind: AppButtonKind.text,
          leading: const Icon(Icons.logout_rounded),
          onPressed: onLogOut,
        ),
        if (deletionRequested)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle_outline),
                const SizedBox(width: AppSpacing.sm),
                Text(l10n.riderDeleteRowSent, style: theme.textTheme.bodyMedium),
              ],
            ),
          )
        else
          Theme(
            data: theme.copyWith(
              textButtonTheme: TextButtonThemeData(
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
              ),
            ),
            child: AppButton(
              label: l10n.riderDeleteRow,
              kind: AppButtonKind.text,
              leading: const Icon(Icons.delete_outline_rounded),
              onPressed: onDelete,
            ),
          ),
        if (version != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              l10n.riderVersion(version),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}
