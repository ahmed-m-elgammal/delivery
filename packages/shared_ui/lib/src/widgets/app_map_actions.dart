import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_button.dart';

/// The way to one stop: the route as the filled button, the phone as the quiet
/// icon beside it.
///
/// Directions is the action a rider takes at every stop, so it takes the filled
/// button and the width; the call is the rarer one and reads as an icon, so the
/// two never look interchangeable. Each side is drawn only when its action is
/// given: no pin and no address draws no route button, no dialler draws no
/// call, and a screen with neither draws no row at all.
class AppMapActions extends StatelessWidget {
  const AppMapActions({
    required this.directionsLabel,
    required this.callLabel,
    this.onDirections,
    this.onCall,
    this.pinned = true,
    super.key,
  });

  /// Already-localized label for the route button (rule 2).
  final String directionsLabel;

  /// Already-localized name for the call button, which is an icon (rule 2).
  final String callLabel;

  /// Opens the route; null leaves the route button out.
  final VoidCallback? onDirections;

  /// Opens the dialler; null leaves the call button out.
  final VoidCallback? onCall;

  /// True when the stop carries a pin, so the button routes to the door.
  /// False searches the text address instead, and says so.
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final route = onDirections == null
        ? null
        : AppButton(
            label: directionsLabel,
            leading: Icon(
              pinned ? Icons.directions_rounded : Icons.search_rounded,
              size: AppIconSize.meta,
            ),
            onPressed: onDirections,
          );
    final call = onCall == null
        ? null
        : AppButton(
            icon: const Icon(Icons.call_rounded, size: AppIconSize.meta),
            tooltip: callLabel,
            kind: AppButtonKind.secondary,
            onPressed: onCall,
          );
    if (route == null && call == null) return const SizedBox.shrink();
    if (call == null) {
      return SizedBox(height: AppSize.primaryAction, child: route);
    }
    if (route == null) {
      // The call alone keeps its word: an icon with nothing beside it would
      // leave the rider guessing what the square does.
      return SizedBox(
        height: AppSize.primaryAction,
        width: double.infinity,
        child: AppButton(
          label: callLabel,
          leading: const Icon(Icons.call_rounded, size: AppIconSize.meta),
          kind: AppButtonKind.secondary,
          onPressed: onCall,
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: SizedBox(height: AppSize.primaryAction, child: route),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: AppSize.primaryAction,
          height: AppSize.primaryAction,
          child: call,
        ),
      ],
    );
  }
}
