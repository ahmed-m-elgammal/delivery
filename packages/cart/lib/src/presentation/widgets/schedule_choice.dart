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
    final answer = await showModalBottomSheet<Object?>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(l10n.scheduleNow),
              selected: chosen == null,
              onTap: () => Navigator.of(sheetContext).pop(_now),
            ),
            for (final at in slots)
              ListTile(
                title: Text(_time(at)),
                selected: chosen == at,
                onTap: () => Navigator.of(sheetContext).pop(at),
              ),
          ],
        ),
      ),
    );
    if (answer == null) return;
    onChanged(identical(answer, _now) ? null : answer as DateTime);
  }

  /// A sentinel for "as soon as possible", so a null pop (dismissed sheet) and
  /// the unscheduled choice cannot be confused.
  static const Object _now = Object();

  static String _time(DateTime at) {
    final hour = at.hour.toString().padLeft(2, '0');
    final minute = at.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
