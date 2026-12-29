import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/menu_photo.dart';
import '../../domain/product.dart';

/// Section header above its menu rows (Ali 52413705's reference: bold
/// name with a crimson accent bar).
class MenuSectionHeader extends StatelessWidget {
  const MenuSectionHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: AppSpacing.xs,
          height: AppSpacing.lg,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: AppFontWeights.emphasis),
        ),
      ],
    );
  }
}

/// One menu item as a full-width row (Ali 52413705's reference,
/// replaces the v1 grid card): photo block with the add button on its
/// bottom corner (or a Sold out badge), name, description line, price.
class MenuItemRow extends StatelessWidget {
  const MenuItemRow({
    required this.product,
    required this.onAdd,
    this.quantity = 0,
    this.onQuantityChanged,
    this.hasOptions = false,
    this.onTap,
    super.key,
  });

  final Product product;

  /// Add tap; refused by the view model for sold-out products.
  final VoidCallback onAdd;

  /// How many of this product are in the cart. 0 shows the add button.
  final int quantity;

  /// Set together with [quantity] to let the row render and change the
  /// current quantity. Null keeps the add-only row, so callers migrate one
  /// at a time.
  final ValueChanged<int>? onQuantityChanged;

  /// True when the item is sold with choices: the row then says so and its
  /// button opens the item, because a customer cannot pick from a row.
  final bool hasOptions;

  /// Row tap: opens the item in place under the row (flow 1.4). Null leaves
  /// the row inert, so only the add button acts.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;
    final onQuantityChanged = this.onQuantityChanged;
    final showStepper = quantity > 0 && onQuantityChanged != null;
    final onTap = this.onTap;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      // the row names the dish and opens it; without the role a reader
      // hears a line of text and cannot tell it is the way in
      child: Semantics(
        button: true,
        child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _MenuPhoto(
              product: product,
              onAdd: onAdd,
              showAdd: !showStepper,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name(languageCode),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    product.description(languageCode),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      PriceLabel(
                        amount: AppNumberFormat.egpFromPiasters(
                          product.pricePiasters,
                          languageCode,
                        ),
                        currency: l10n.currencyEgp,
                      ),
                      // a weighed item's figure is the price of a kilo, said
                      // so: the same number beside "per kg" is not the price of
                      // one bag of rice
                      if (product.soldByWeight) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          l10n.itemPerKilo,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      // what the customer still has to pick: an amount for a
                      // weighed item, the choices for one with options
                      if (hasOptions || product.soldByWeight) ...[
                        const SizedBox(width: AppSpacing.xs),
                        AppStatusPill(
                          label: product.soldByWeight
                              ? l10n.itemChooseAmount
                              : l10n.itemChooseOptions,
                          tone: AppStatusTone.inProgress,
                        ),
                      ],
                      const Spacer(),
                      // The stepper grows in from the row's end while the add
                      // button on the photo shrinks away, so an add reads as
                      // one control turning into the other rather than two
                      // widgets swapping places.
                      AnimatedSwitcher(
                        duration: AppMotion.resolve(context, AppMotion.addMorph),
                        switchInCurve: AppMotion.enter,
                        switchOutCurve: AppMotion.exit,
                        // grows in from the row's end, which is the right in
                        // English and the left in Arabic
                        transitionBuilder: (child, animation) => SizeTransition(
                          sizeFactor: animation,
                          axis: Axis.horizontal,
                          alignment: AlignmentDirectional.centerEnd,
                          child: FadeTransition(opacity: animation, child: child),
                        ),
                        child: showStepper
                            // min 0: the last tap removes the line instead of
                            // leaving a one-item row the customer cannot clear
                            ? QuantityStepper(
                                key: const ValueKey('stepper'),
                                value: quantity,
                                valueLabel: AppNumberFormat.integer(
                                  quantity,
                                  languageCode,
                                ),
                                // the row's own item, so a customer hearing a
                                // list of steppers knows which one they are on
                                decreaseLabel: l10n.itemRemoveOneNamed(
                                  product.name(languageCode),
                                ),
                                increaseLabel: l10n.itemAddAnotherNamed(
                                  product.name(languageCode),
                                ),
                                min: 0,
                                onChanged: onQuantityChanged,
                              )
                            : const SizedBox.shrink(key: ValueKey('add')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

/// Menu item photo with the circular add button on its bottom end
/// corner; sold-out items get the badge and no button.
class _MenuPhoto extends StatelessWidget {
  const _MenuPhoto({
    required this.product,
    required this.onAdd,
    required this.showAdd,
  });

  final Product product;
  final VoidCallback onAdd;

  /// False once the row shows its own stepper: two ways to add would be
  /// one too many.
  final bool showAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    return SizedBox(
      width: AppSize.menuPhoto,
      height: AppSize.menuPhoto,
      child: Stack(
        children: [
          // the vendor's own photo when the menu has one; the designed empty
          // slot otherwise, so a vendor with no photo still looks finished
          Positioned.fill(
            child: menuPhotoUrl(product.imageKey) == null
                ? const AppPhotoPlaceholder()
                : AppImage.network(
                    menuPhotoUrl(product.imageKey)!,
                    fit: BoxFit.cover,
                    // a photo the gateway no longer has reads as the same
                    // empty slot an item with no photo draws, not as a fault
                    fallback: const AppPhotoPlaceholder(),
                  ),
          ),
          if (product.soldOut)
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: AppStatusPill(
                  label: l10n.soldOut,
                  tone: AppStatusTone.neutral,
                ),
              ),
            )
          else
            // AppIconButton keeps a 48px hit area while the visible
            // circle stays AppSize.addButton (MVVM audit A3). The button
            // leaves the tree once the row shows its stepper, so there is
            // never a second, invisible way to add the same product.
            Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Transform.translate(
                offset: const Offset(0, AppSpacing.xs),
                child: AnimatedSwitcher(
                  duration: AppMotion.resolve(context, AppMotion.addMorph),
                  switchInCurve: AppMotion.enter,
                  switchOutCurve: AppMotion.exit,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(scale: animation, child: child),
                  ),
                  child: showAdd
                      ? AppIconButton(
                          key: const ValueKey('add'),
                          icon: Icons.add_rounded,
                          label: l10n.itemAddNamed(product.name(languageCode)),
                          onTap: onAdd,
                          haptic: AppHaptic.selection,
                          diameter: AppSize.addButton,
                          iconSize: AppIconSize.meta,
                          background: AppColors.primary,
                          foreground: AppColors.onPrimary,
                        )
                      : const SizedBox.shrink(key: ValueKey('added')),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
