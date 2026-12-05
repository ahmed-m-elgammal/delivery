import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// Home header (wireframe 1-home): deliver-to address block, cart icon
/// with the item-count badge on the trailing side. The Speed M brand
/// mark leads the header per Ali 52327382.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    required this.address,
    required this.cartItemCount,
    this.onCartTap,
    super.key,
  });

  final String address;
  final int cartItemCount;

  /// Cart entry action; the shell routes guests to sign-in first
  /// (Ali 52467270).
  final VoidCallback? onCartTap;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Image.asset(
            'assets/brand/marketak_icon.png',
            package: 'shared_ui',
            width: AppSize.headerLogo,
            height: AppSize.headerLogo,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          // the live catalog has no address yet: show no empty "deliver to"
          child: address.isEmpty
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.deliverTo,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          size: AppIconSize.meta,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            address,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: AppFontWeights.emphasis,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: AppIconSize.meta,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ],
                ),
        ),
        AppCartButton(
          count: cartItemCount,
          onTap: onCartTap ?? () {},
          foreground: AppColors.textPrimary,
          iconSize: AppIconSize.headerAction,
        ),
      ],
    );
  }
}
