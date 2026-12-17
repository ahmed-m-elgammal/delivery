import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The sticky bar at the bottom of checkout: one place order button that stays
/// on screen while the page scrolls, so the action never sits below three cards
/// on a small phone.
class CheckoutBar extends StatelessWidget {
  const CheckoutBar({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: AppSize.hairline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: child,
        ),
      ),
    );
  }
}
