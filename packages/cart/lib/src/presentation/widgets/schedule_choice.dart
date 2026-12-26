import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../schedule_slots.dart';

/// When the order should arrive: now, or a chosen half-hour slot (0345).
///
/// One row, because a scheduled order is still an ordinary cart. The slots come
/// from [scheduleSlots], so the times offered are the ones the server will take:
/// the floor, rounded to the half hour, and never a time already past.
class ScheduleChoice extends StatelessWidget {
  const ScheduleChoice({
    required this.slot,
    required this.onChanged,
    this.floor = const Duration(minutes: 30),
    this.clock,
    super.key,
  });

  /// The chosen slot, or null for an order placed for now.
  final DateTime? slot;
  final ValueChanged<DateTime?> onChanged;

  /// The server's floor (0345). The picker offers nothing earlier.
  final Duration floor;

  /// The clock, so a test can pin it; the device's now otherwise.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final chosen = slot;
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.scheduleTitle,
            style: theme.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
        ),
        AppChip(
          label: chosen == null ? l10n.scheduleNow : _time(chosen),
          selected: chosen != null,
          onSelected: (_) => _pick(context, l10n),
        ),
      ],
    );
  }

  Future<void> _pick(BuildContext context, CartLocalizations l10n) async {
    final now = (clock ?? DateTime.now)();
    // the window the server takes (0351): from the floor to midnight tonight,
    // because a scheduled order is for today (rules-v1 Q32). The shop's own
    // hours come from schedule_slots (0354) when the picker reads them.
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final slots = scheduleSlots(
      now: now,
      floor: floor,
      within: midnight.difference(now),
    );
    if (slots.isEmpty) return;
    var index = slot == null ? -1 : slots.indexOf(slot!);
    // a slot chosen before this list was drawn is still the customer's choice;
    // keep it rather than silently showing something else
    if (slot != null && index < 0) index = slots.length - 1;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          void move(int next) {
            setSheetState(() => index = next);
            onChanged(next < 0 ? null : slots[next]);
          }

          final chosen = index < 0 ? null : slots[index];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.scheduleTitle,
                          style: Theme.of(sheetContext).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: MaterialLocalizations.of(
                          sheetContext,
                        ).closeButtonTooltip,
                        onPressed: () => Navigator.of(sheetContext).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // one control: minus, how long from now with the clock time
                  // under it, plus. Half-hour steps, floored, and never past
                  // the window the server accepts.
                  Row(
                    children: [
                      IconButton.filledTonal(
                        icon: const Icon(Icons.remove_rounded),
                        tooltip: l10n.scheduleEarlier,
                        onPressed: index <= -1 ? null : () => move(index - 1),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              _howFar(
                                l10n,
                                index < 0 ? null : 30 * (index + 1),
                              ),
                              textAlign: TextAlign.center,
                              style: Theme.of(sheetContext).textTheme.titleMedium,
                            ),
                            if (chosen != null)
                              Text(
                                l10n.scheduleBy(
                                  MaterialLocalizations.of(sheetContext)
                                      .formatTimeOfDay(
                                        TimeOfDay.fromDateTime(chosen),
                                      ),
                                ),
                                textAlign: TextAlign.center,
                                style: Theme.of(sheetContext).textTheme.bodySmall
                                    ?.copyWith(color: AppColors.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        icon: const Icon(Icons.add_rounded),
                        tooltip: l10n.scheduleLater,
                        onPressed: index >= slots.length - 1
                            ? null
                            : () => move(index + 1),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// The value the control reads: as soon as possible, or how long from now.
  ///
  /// Counted in half hours from the floor rather than from the wall clock, so
  /// the first step reads "in 30 minutes" even when the floor rounds it to a
  /// clock time 53 minutes away.
  static String _howFar(CartLocalizations l10n, int? minutes) {
    if (minutes == null) return l10n.scheduleNow;
    if (minutes < 60) return l10n.scheduleInMinutes(minutes);
    if (minutes < 24 * 60) return l10n.scheduleInHours(minutes ~/ 60);
    return l10n.scheduleInDays(minutes ~/ (24 * 60));
  }

  static String _time(DateTime at) {
    final hour = at.hour.toString().padLeft(2, '0');
    final minute = at.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
