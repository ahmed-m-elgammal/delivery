import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The free-cancel promise, with the number the backend actually keeps: the
/// dashboard setting `cancel_window_min` snapshotted into the order, or the
/// vendor's acceptance, whichever comes first (0035, 0120).
///
/// The screen draws this only when it could read that setting. A build that
/// could not read it promises nothing rather than repeating a constant the
/// server might not honour.
class CancelWindowNote extends StatelessWidget {
  const CancelWindowNote({
    required this.windowMinutes,
    this.scheduled = false,
    super.key,
  });

  /// Minutes the customer may cancel for free, as the setting holds them.
  final int windowMinutes;

  /// True for an order placed for a later time: the window then counts back
  /// from the chosen time (0352), so the note says so instead of promising a
  /// window from the tap that would be gone five minutes after placing.
  final bool scheduled;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final text = scheduled
        ? l10n.freeCancelScheduledNote(
            AppNumberFormat.integer(windowMinutes, languageCode),
          )
        : l10n.freeCancelNote(windowMinutes);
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
              text,
              style: theme.bodySmall?.copyWith(color: AppColors.onPrimarySoft),
            ),
          ),
        ],
      ),
    );
  }
}
