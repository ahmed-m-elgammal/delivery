import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The addresses this order could go to, over the checkout screen.
///
/// Pops with the id of the address the customer picked, or [addNew] when they
/// asked for a new one. A dismiss answers null, which changes nothing: the
/// order keeps the address it already had.
class AddressPickerSheet extends StatelessWidget {
  const AddressPickerSheet({
    required this.addresses,
    required this.selectedId,
    this.canAddNew = true,
    super.key,
  });

  /// The answer that means "add a new address", next to an address id in the
  /// same return value. Never shown to the customer.
  static const addNew = 'add_new_address';

  /// The addresses the customer saved, the default first.
  final List<CustomerAddress> addresses;

  /// The address the order goes to now, so the sheet opens on the live choice
  /// instead of making the customer work out which one it is.
  final String? selectedId;

  /// Whether the sheet offers a new address. The home header opens the same
  /// sheet, and a build with no address book has no address screen to send the
  /// customer to, so the button is left out there instead of going nowhere.
  final bool canAddNew;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.addressPickerTitle, style: textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        // the list takes the room its addresses need and scrolls once they
        // need more than the sheet has, so the button below stays in reach
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              if (addresses.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    l10n.addressPickerEmpty,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              for (final address in addresses)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _AddressChoice(
                    address: address,
                    selected: address.id == selectedId,
                    onTap: () => Navigator.of(context).pop(address.id),
                  ),
                ),
            ],
          ),
        ),
        if (canAddNew) ...[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: l10n.addNewAddress,
            kind: AppButtonKind.secondary,
            onPressed: () => Navigator.of(context).pop(addNew),
          ),
        ],
      ],
    );
  }
}

/// One address in the sheet: the pick control, the customer's own label, the
/// line and the phone.
class _AddressChoice extends StatelessWidget {
  const _AddressChoice({
    required this.address,
    required this.selected,
    required this.onTap,
  });

  final CustomerAddress address;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final label = address.label;
    return AppCard(
      onTap: onTap,
      color: selected ? AppColors.primarySoft : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_unchecked_rounded,
            color: selected ? AppColors.primary : AppColors.textSecondary,
            size: AppIconSize.step,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (label != null && label.isNotEmpty)
                      Flexible(
                        child: Text(
                          label,
                          style: textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (address.isDefault) ...[
                      const SizedBox(width: AppSpacing.xs),
                      AppStatusPill(
                        label: l10n.addressIsDefault,
                        tone: AppStatusTone.success,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                AppBidiText(address.line, style: textTheme.bodyMedium),
                if (address.phone.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    address.phone,
                    textDirection: TextDirection.ltr,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
