import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// Bottom cart bar on the vendor page (wireframe 2-vendor: item count
/// and total on the start side, View cart on the end side).
///
/// The bar is absent while the cart is empty and rises into place on the
/// first item, so the vendor page starts clean and the bar arriving is the
/// confirmation that something was added (Ali 61442299, Wave 1).
class CartBar extends StatelessWidget {
  const CartBar({
    required this.itemCount,
    required this.totalPiasters,
    this.onTap,
    super.key,
  });

  final int itemCount;
  final int totalPiasters;

  /// View-cart action; the shell routes guests to sign-in first
  /// (Ali 52467270). Null until the cart screen lands.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (itemCount <= 0) return const SizedBox.shrink();
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;
    return _CartBarEntrance(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppCard(
            color: AppColors.primary,
            onTap: onTap ?? () {},
            child: Row(
              children: [
                Text(
                  l10n.cartBarLabel(
                    itemCount,
                    AppNumberFormat.integer(itemCount, languageCode),
                    AppNumberFormat.egpFromPiasters(totalPiasters, languageCode),
                    l10n.currencyEgp,
                  ),
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.onPrimary,
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
                const Spacer(),
                Text(
                  l10n.viewCart,
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.onPrimary,
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
                // Direction-aware on its own: chevron_right_rounded carries
                // matchTextDirection in the pinned Flutter SDK, so Icon
                // mirrors it in RTL. Do not swap it by hand.
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.onPrimary,
                  size: AppIconSize.meta,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Grows and fades [child] in from the bottom edge when the bar first
/// appears. Motion off (reduced motion or the test switch) shows it at once.
class _CartBarEntrance extends StatelessWidget {
  const _CartBarEntrance({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolve(context, AppMotion.cartBar);
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: AppMotion.enter,
      builder: (context, value, inner) => SizeTransition(
        sizeFactor: AlwaysStoppedAnimation<double>(value),
        alignment: Alignment.topCenter,
        child: FadeTransition(
          opacity: AlwaysStoppedAnimation<double>(value),
          child: inner,
        ),
      ),
      child: child,
    );
  }
}
