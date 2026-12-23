import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The bottom of the order screen: the one step, taken by a swipe.
///
/// The step is the only thing a rider can do here that the customer hears
/// about, so it never sits under a plain tap: the thumb travels the width of
/// the bar first. With no step to take (an order the kitchen has not finished)
/// the bar carries the message instead, and nothing else.
class RiderOrderActionsBar extends StatelessWidget {
  const RiderOrderActionsBar({
    required this.busy,
    required this.onConfirmed,
    this.swipeLabel,
    this.problem,
    this.supportLine,
    super.key,
  });

  /// The words on the swipe, already localized; null when this bag has no step.
  final String? swipeLabel;

  /// A step is being saved: the swipe is inert until it lands.
  final bool busy;

  final VoidCallback onConfirmed;

  /// The refusal the last step hit, already localized.
  final String? problem;

  /// Shown when handing the order back is a support call: past pickup no
  /// action on this screen can succeed, so the bar says where to go.
  final String? supportLine;

  @override
  Widget build(BuildContext context) {
    final label = swipeLabel;
    if (label == null && problem == null && supportLine == null) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  problem!,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.error),
                ),
              ),
            if (label != null)
              AppSwipeConfirm(
                label: label,
                busy: busy,
                onConfirmed: onConfirmed,
              ),
            if (supportLine != null)
              Padding(
                padding: EdgeInsets.only(
                  top: label == null ? 0 : AppSpacing.xs,
                ),
                child: Text(
                  supportLine!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
