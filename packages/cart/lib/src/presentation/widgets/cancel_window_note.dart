import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The free-cancel promise: free until the shop accepts the order (0363).
///
/// It used to be a number of minutes - five from the tap, or an hour before a
/// chosen time - and both of those promised something the clock could take away
/// before the customer had a chance to use it. The promise is now a moment that
/// only the shop can end, so there is nothing here to read from settings and
/// nothing to count.
///
/// The screen still draws it only when it could read the checkout policy at all:
/// a build with no backend behind it promises no cancel feature rather than a
/// line that does nothing.
class CancelWindowNote extends StatelessWidget {
  const CancelWindowNote({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.schedule_rounded,
            size: AppIconSize.meta,
            color: AppColors.primary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              l10n.freeCancelUntilAccepted,
              style: theme.bodySmall?.copyWith(color: AppColors.onPrimarySoft),
            ),
          ),
        ],
      ),
    );
  }
}
