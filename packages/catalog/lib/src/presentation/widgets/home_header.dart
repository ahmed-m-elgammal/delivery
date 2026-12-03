import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// Home header: the Speed M mark (Ali, Telegram 52327382: the home
/// screen's icon/logo is the capital M from the final brand artwork)
/// next to the delivery address selector.
class HomeHeader extends StatelessWidget {
  const HomeHeader({required this.address, super.key});

  /// Already-localized address label.
  final String address;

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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.deliverTo,
                style: textTheme.bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      address,
                      style: textTheme.titleSmall
                          ?.copyWith(fontWeight: AppFontWeights.emphasis),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: AppIconSize.meta,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
