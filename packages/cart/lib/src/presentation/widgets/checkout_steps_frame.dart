import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The checkout's step strip over the body of the step in hand.
///
/// The strip is the existing [AppStepTracker], which already draws a check for
/// a step behind, a dot for the step in hand and a plain ring for one ahead,
/// follows the text direction, and caps the text scale instead of cutting a
/// word. A step past the furthest reached is drawn as a ring and refuses the
/// tap; the ring is the whole statement, with no toast to explain it.
class CheckoutStepsFrame extends StatelessWidget {
  const CheckoutStepsFrame({
    required this.labels,
    required this.active,
    required this.reachable,
    required this.onStepTap,
    required this.child,
    this.notice,
    super.key,
  });

  /// Already-localized step labels, in order.
  final List<String> labels;

  /// The step in hand.
  final int active;

  /// The steps the strip may jump to, 0-based.
  final Set<int> reachable;

  final ValueChanged<int> onStepTap;

  /// The step in hand, already built.
  final Widget child;

  /// A line above the strip, such as the cart's failed write to the device.
  final Widget? notice;

  @override
  Widget build(BuildContext context) {
    final notice = this.notice;
    return Column(
      children: [
        if (notice != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: notice,
          ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            0,
          ),
          child: AppStepTracker(
            steps: labels,
            done: active,
            active: active,
            reachable: reachable,
            onStepTap: onStepTap,
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
