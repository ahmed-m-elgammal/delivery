import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../checkout_schedule.dart';

/// When the order should arrive: now, or a time the server offers (0352, 0354).
///
/// One row, because a scheduled order is still an ordinary cart. The times come
/// from [CheckoutSchedule], which asks the server: the floor, the same day, the
/// shop's hours and her capacity are the backend's rules, and a picker that kept
/// its own copy of any of them could step the customer somewhere place_order
/// refuses.
///
/// The stepper is the control Ali asked for on 26 Dec 2026: a value that reads
/// how far away the time is, with the clock time under it, stepped in the
/// server's own half hours.
class ScheduleChoice extends StatelessWidget {
  const ScheduleChoice({
    required this.schedule,
    required this.onOpen,
    this.clock,
    super.key,
  });

  /// The chosen time and the times on offer.
  final CheckoutSchedule schedule;

  /// Told when the picker opens, so the times can be read again: a list drawn
  /// an hour ago may have lost its first half hour.
  final VoidCallback onOpen;

  /// The clock, so a test and a golden can pin it; the device's now otherwise.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: schedule,
      builder: (context, _) {
        final chosen = schedule.slot;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.scheduleTitle,
                    style: theme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                AppChip(
                  label: chosen == null
                      ? l10n.scheduleNow
                      : AppDateFormat.time(
                          chosen.toLocal(),
                          _language(context),
                        ),
                  selected: chosen != null,
                  onSelected: (_) => _pick(context, l10n),
                ),
              ],
            ),
            // the cart came back with a time that had gone: the row reads
            // "now" again, and the customer is told rather than finding out
            // when the food arrives for a time they are not there for
            if (schedule.droppedOnRestore)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  l10n.scheduleRestoredGone,
                  key: const Key('schedule_restored_gone'),
                  style: theme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _pick(BuildContext context, CartLocalizations l10n) async {
    onOpen();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 20),
          child: ListenableBuilder(
            listenable: schedule,
            builder: (sheetContext, _) => _sheet(sheetContext, l10n),
          ),
        ),
      ),
    );
    // the sheet is gone: "that time has gone" was about this visit
    schedule.sheetClosed();
  }

  Widget _sheet(BuildContext context, CartLocalizations l10n) {
    final theme = Theme.of(context).textTheme;
    final chosen = schedule.slot;
    final slots = schedule.slots;
    final index = chosen == null ? -1 : slots.indexOf(chosen);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.scheduleTitle, style: theme.titleMedium),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (schedule.loading)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(l10n.scheduleChecking, style: theme.bodyMedium),
          )
        else if (schedule.failed || slots.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              l10n.scheduleUnavailable,
              key: const Key('schedule_unavailable'),
              style: theme.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
          )
        else ...[
          // the customer tapped a time that had gone while this sheet was open:
          // it is said out loud, and the times below are the ones just read
          if (schedule.timeGone)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                l10n.scheduleTapGone,
                key: const Key('schedule_tap_gone'),
                style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
            )
          // the customer's time is gone and this is the nearest one instead
          else if (schedule.moved)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                l10n.scheduleTimeGone,
                key: const Key('schedule_time_gone'),
                style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
            ),
          Row(
            children: [
              IconButton.filledTonal(
                icon: const Icon(Icons.remove_rounded),
                tooltip: l10n.scheduleEarlier,
                onPressed: index <= -1
                    ? null
                    : () => schedule.set(index == 0 ? null : slots[index - 1]),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      _howFar(l10n, chosen, (clock ?? DateTime.now)()),
                      textAlign: TextAlign.center,
                      style: theme.titleMedium,
                    ),
                    if (chosen != null)
                      Text(
                        l10n.scheduleBy(
                          AppDateFormat.time(
                            chosen.toLocal(),
                            _language(context),
                          ),
                        ),
                        textAlign: TextAlign.center,
                        style: theme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.add_rounded),
                tooltip: l10n.scheduleLater,
                onPressed: index >= slots.length - 1
                    ? null
                    : () => schedule.set(slots[index + 1]),
              ),
            ],
          ),
        ],
      ],
    );
  }

  static String _language(BuildContext context) =>
      Localizations.localeOf(context).languageCode;

  /// How far away the chosen time is, in the customer's words.
  ///
  /// Counted from the clock rather than from the step number, because the
  /// server's list is what decides the times: the first step is not always half
  /// an hour away.
  static String _howFar(CartLocalizations l10n, DateTime? at, DateTime now) {
    if (at == null) return l10n.scheduleNow;
    final minutes = at.difference(now).inMinutes;
    // Half an hour is said as half an hour, not as "30 minutes", and an ICU
    // plural cannot carry an =30 case, so it is its own key. Ninety minutes
    // reads as "in 1 hour" here, so it needs no equivalent.
    if (minutes == 30) return l10n.scheduleInHalfHour;
    if (minutes < 60) return l10n.scheduleInMinutes(minutes < 1 ? 1 : minutes);
    if (minutes < 24 * 60) return l10n.scheduleInHours(minutes ~/ 60);
    return l10n.scheduleInDays(minutes ~/ (24 * 60));
  }
}
