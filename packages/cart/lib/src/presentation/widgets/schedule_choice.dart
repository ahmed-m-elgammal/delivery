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
    final slots = scheduleSlots(now: now, floor: floor);
    final chosen = slot;
    // the sheet: a title and a close, then the slots as one tight list, with
    // the chosen one marked so reopening it is never a blank list
    final offered = [
      for (final at in slots) at,
      // a slot chosen before this list was drawn is still the customer's
      // choice, so it is shown rather than silently dropped
      if (chosen != null && !slots.contains(chosen)) chosen,
    ]..sort();
    final answer = await showModalBottomSheet<Object?>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 4),
              child: Row(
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
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  _slot(
                    sheetContext,
                    label: l10n.scheduleNow,
                    chosen: chosen == null,
                    onTap: () => Navigator.of(sheetContext).pop(_now),
                  ),
                  for (final at in offered)
                    _slot(
                      sheetContext,
                      label: _time(at),
                      chosen: chosen == at,
                      onTap: () => Navigator.of(sheetContext).pop(at),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (answer == null) return;
    onChanged(identical(answer, _now) ? null : answer as DateTime);
  }

  /// One choice in the sheet: a tight row, and a check on the one in force.
  static Widget _slot(
    BuildContext context, {
    required String label,
    required bool chosen,
    required VoidCallback onTap,
  }) => ListTile(
    dense: true,
    visualDensity: VisualDensity.compact,
    contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 0),
    title: Text(label),
    selected: chosen,
    trailing: chosen ? const Icon(Icons.check_rounded, size: 20) : null,
    onTap: onTap,
  );

  /// A sentinel for "as soon as possible", so a null pop (dismissed sheet) and
  /// the unscheduled choice cannot be confused.
  static const Object _now = Object();

  static String _time(DateTime at) {
    final hour = at.hour.toString().padLeft(2, '0');
    final minute = at.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
