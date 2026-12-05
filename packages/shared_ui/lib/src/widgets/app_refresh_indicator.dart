import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Pull to refresh, one wrapper for every list the customer can re-read
/// (home, orders, the vendor menu): brand colour, token spacing and the
/// same behaviour in both languages.
///
/// The child must be a scrollable that always scrolls
/// ([AlwaysScrollableScrollPhysics]), otherwise the gesture never reaches
/// the indicator on a list that fits on the screen.
class AppRefreshIndicator extends StatelessWidget {
  const AppRefreshIndicator({
    required this.onRefresh,
    required this.child,
    this.semanticsLabel,
    super.key,
  });

  /// Runs while the indicator spins; the indicator retracts when the
  /// returned future completes, so await the real re-read.
  final Future<void> Function() onRefresh;

  /// The scrollable being refreshed.
  final Widget child;

  /// Screen-reader label; the platform default is used when null.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      strokeWidth: AppSize.spinnerStroke,
      displacement: AppSpacing.xl,
      semanticsLabel: semanticsLabel,
      child: child,
    );
  }
}
