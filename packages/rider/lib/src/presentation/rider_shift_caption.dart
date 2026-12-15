import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/rider_localizations.dart';

/// The line under the pill while a shift is open: when it started, and the way
/// into the shift's own screen.
///
/// It is the only place the shift is named on the home, because the pill above
/// it answers a different question. The pill says whether work is coming now;
/// this line says he is in a period, and a rider reading his money or his
/// history still has to see both.
class RiderShiftCaption extends StatelessWidget {
  const RiderShiftCaption({
    required this.startedAt,
    required this.locale,
    required this.onTap,
    super.key,
  });

  /// When the period started. Null hides the line: a caption with no time
  /// would be a claim the server never made.
  final DateTime? startedAt;

  final String locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final at = startedAt;
    if (at == null) return const SizedBox.shrink();
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
          child: Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: AppIconSize.meta,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  l10n.riderShiftSince(AppDateFormat.time(at, locale)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              // direction-aware on its own: the chevron points the way the
              // paragraph reads, so it is "forward" in both languages
              const Icon(
                Icons.chevron_right_rounded,
                size: AppIconSize.meta,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
