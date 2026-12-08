import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// The tabs at the top of the rider home: the live deliveries, the money, and
/// the history. One tap between them, no bottom bar and no second entry point
/// (the approved plan's shape). The strip is chips because shared_ui has no
/// segmented tab bar, and a second tab bar in the app would be a component to
/// keep in step with the first.
///
/// The three are separate questions and the screens behind them do not overlap:
/// what is on my hands now, what it is worth to me, and what I have finished.
/// History is only there when the app was wired with a reader for it, so a
/// build without one shows two tabs rather than a tab that leads nowhere.
class RiderHomeTabs extends StatelessWidget {
  const RiderHomeTabs({
    required this.index,
    required this.onSelected,
    required this.now,
    required this.money,
    this.history,
    super.key,
  });

  /// 0 is [now], 1 is [money], 2 is [history].
  final int index;

  final ValueChanged<int> onSelected;
  final Widget now;
  final Widget money;
  final Widget? history;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final tabs = <(String, int)>[
      (l10n.riderDoneTabNow, 0),
      (l10n.riderDoneTabDone, 1),
      if (history != null) (l10n.riderDoneTabHistory, 2),
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          // One control, not buttons side by side: the choices sit inside a
          // single quiet track, so the selected one reads as the current tab
          // rather than as the screen's primary action.
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.quietSurface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Row(
              children: [
                for (final (i, tab) in tabs.indexed) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: AppChip(
                      label: tab.$1,
                      selected: index == tab.$2,
                      onSelected: (_) => onSelected(tab.$2),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        // every tab stays mounted, so a switch back to the list does not
        // re-read the orders and the money tab keeps the page it had
        Expanded(
          child: AppTabSwitcher(
            index: index,
            children: [now, money, ?history],
          ),
        ),
      ],
    );
  }
}
