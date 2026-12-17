import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The special request row (Ali's reference, 17 Dec): one tappable row that
/// opens the note field, instead of a three-line box taking the page before the
/// customer has anything to say. Once a note is saved the row shows the words
/// they wrote, so the request is never hidden behind an icon.
class SpecialRequestRow extends StatelessWidget {
  const SpecialRequestRow({
    required this.note,
    required this.onOpen,
    super.key,
  });

  /// The note already saved for this order; empty when there is none.
  final String note;

  /// Opens the note sheet.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final hasNote = note.trim().isNotEmpty;
    return AppCard(
      onTap: onOpen,
      child: Row(
        children: [
          const _NoteBadge(),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.specialRequestLabel, style: theme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  hasNote ? note : l10n.specialRequestSubtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.bodySmall?.copyWith(
                    color: hasNote
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: AppIconSize.headerAction,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _NoteBadge extends StatelessWidget {
  const _NoteBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSize.iconBadge,
      height: AppSize.iconBadge,
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: const Icon(
        Icons.chat_bubble_outline_rounded,
        size: AppIconSize.rowLeading,
        color: AppColors.primary,
      ),
    );
  }
}
