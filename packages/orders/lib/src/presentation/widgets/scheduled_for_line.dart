import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/orders_localizations.dart';

/// When a scheduled order is for (0352).
///
/// The customer chose this time, so the tracking screen says it back in the
/// app's one clock format ([AppDateFormat.time]) rather than a hand-built
/// string, in both languages. An order placed for now draws no line at all.
class ScheduledForLine extends StatelessWidget {
  const ScheduledForLine({
    required this.at,
    required this.languageCode,
    super.key,
  });

  /// The slot, as the backend sent it.
  final DateTime at;

  /// The language the clock is written in.
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    return Row(
      children: [
        const Icon(
          Icons.schedule_rounded,
          color: AppColors.primary,
          size: AppIconSize.meta,
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          l10n.scheduledFor(AppDateFormat.time(at.toLocal(), languageCode)),
          key: const Key('order_scheduled_for'),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.primary),
        ),
      ],
    );
  }
}
