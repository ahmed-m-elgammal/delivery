import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

/// The two tabs at the top of the Orders screen: the open deliveries, and the
/// money. One tap between them, no bottom bar and no second entry point (the
/// approved plan's shape). The strip is two chips because shared_ui has no
/// segmented tab bar, and a second tab bar in the app would be a component to
/// keep in step with the first.
class RiderHomeTabs extends StatelessWidget {
  const RiderHomeTabs({
    required this.index,
    required this.onSelected,
    required this.now,
    required this.done,
    super.key,
  });

  /// 0 is [now], 1 is [done].
  final int index;

  final ValueChanged<int> onSelected;
  final Widget now;
  final Widget done;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: AppChip(
                  label: l10n.riderDoneTabNow,
                  selected: index == 0,
                  onSelected: (_) => onSelected(0),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppChip(
                  label: l10n.riderDoneTabDone,
                  selected: index == 1,
                  onSelected: (_) => onSelected(1),
                ),
              ),
            ],
          ),
        ),
        // every tab stays mounted, so a switch back to the list does not
        // re-read the orders and the money tab keeps the page it had
        Expanded(
          child: AppTabSwitcher(index: index, children: [now, done]),
        ),
      ],
    );
  }
}
