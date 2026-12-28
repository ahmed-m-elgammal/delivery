import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import 'address_choice_card.dart';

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
                  child: AddressChoiceCard(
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
