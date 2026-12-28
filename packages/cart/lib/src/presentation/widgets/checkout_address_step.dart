import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../../domain/pickup_rules.dart';
import '../cart_view_model.dart';
import 'address_choice_card.dart';
import 'cart_schedule_section.dart';
import 'fulfilment_choice.dart';
import 'pickup_point_card.dart';

/// Step 2 of the checkout: where the order goes, and when.
///
/// The address was a sheet opened from a card; here the saved addresses are a
/// list in the step, so the customer sees what they are choosing between
/// instead of opening one row at a time. Under the choice sit the door details
/// the rider needs - floor, flat, landmark and the note - which the address
/// form collects and nothing in the checkout used to show again.
class CheckoutAddressStep extends StatelessWidget {
  const CheckoutAddressStep({
    required this.viewModel,
    required this.onAddAddress,
    this.canAddNew = true,
    this.areaLine,
    super.key,
  });

  final CartViewModel viewModel;

  /// Opens the address form; the saved address becomes this order's address.
  final VoidCallback onAddAddress;

  /// Whether this build has somewhere to save an address, so the button is
  /// offered only when it goes somewhere.
  final bool canAddNew;

  /// The service area and estimate under the address, already localized: what
  /// the customer is told about this delivery before they confirm it.
  final String? areaLine;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Builder(
      builder: (context) {
        final addresses = viewModel.addresses;
        final selected = viewModel.selectedAddress;
        // pickup is closed to the customer (Ali, 28 Dec): the chips that offered
        // it are not drawn, so this step is delivery only. The choice, the
        // branch card and the copy behind it are untouched.
        final pickup = customerPickupOffered && viewModel.pickup;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (customerPickupOffered) ...[
              FulfilmentChoice(
                value: viewModel.fulfilment,
                pickupAvailable: viewModel.pickupAvailable,
                pickupBlockedLine: viewModel.pickupAvailable
                    ? null
                    : viewModel.parts.length > 1
                    ? l10n.pickupBlockedOneVendor
                    : l10n.pickupBlockedNoBranch,
                onChanged: viewModel.setFulfilment,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            // collecting at the branch has no door to pick, so the branch the
            // customer walks into takes the place of the address list
            if (pickup)
              PickupPointCard(
                branchName: viewModel.parts.first.vendor.branchName ?? '',
                branchAddress: viewModel.parts.first.vendor.branchAddress ?? '',
              )
            else ...[
              Text(
                l10n.addressPickerTitle,
                style: theme.titleMedium?.copyWith(
                  fontWeight: AppFontWeights.emphasis,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (viewModel.addressesFailed) ...[
                Text(
                  l10n.addressesLoadFailed,
                  style: theme.bodyMedium?.copyWith(color: AppColors.error),
                ),
                const SizedBox(height: AppSpacing.xs),
                AppButton(
                  label: l10n.addressesRetry,
                  kind: AppButtonKind.text,
                  onPressed: viewModel.retryAddresses,
                ),
              ] else if (addresses.isEmpty)
                Text(
                  l10n.addressPickerEmpty,
                  style: theme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              for (final address in addresses)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AddressChoiceCard(
                    address: address,
                    selected: address.id == selected?.id,
                    onTap: () => viewModel.selectAddress(address.id),
                  ),
                ),
              if (canAddNew) ...[
                const SizedBox(height: AppSpacing.xs),
                AppButton(
                  label: l10n.addNewAddress,
                  kind: AppButtonKind.secondary,
                  onPressed: onAddAddress,
                ),
              ],
              if (selected != null) ...[
                const SizedBox(height: AppSpacing.md),
                _DoorDetails(address: selected, areaLine: areaLine),
              ],
              const SizedBox(height: AppSpacing.md),
              CartScheduleSection(
                schedule: viewModel.schedule,
                onOpen: viewModel.loadScheduleSlots,
              ),
            ],
          ],
        );
      },
    );
  }
}

/// What the rider needs once they reach the street: the floor, the flat, the
/// landmark and the customer's note for them, read-only.
///
/// Every part is optional and most addresses have none of them, so the card is
/// drawn only for the parts this address actually has. It says nothing when it
/// has nothing to say, rather than a row of dashes.
class _DoorDetails extends StatelessWidget {
  const _DoorDetails({required this.address, this.areaLine});

  final CustomerAddress address;

  /// The area and estimate, already localized, under the door details.
  final String? areaLine;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final rows = <(String, String)>[
      if (_has(address.floor)) (l10n.addressFloorLabel, address.floor!),
      if (_has(address.apartment))
        (l10n.addressApartmentLabel, address.apartment!),
      if (_has(address.landmark))
        (l10n.addressLandmarkLabel, address.landmark!),
      if (_has(address.note)) (l10n.addressNoteLabel, address.note!),
    ];
    final area = areaLine;
    if (rows.isEmpty && (area == null || area.isEmpty)) {
      return const SizedBox.shrink();
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.deliverTo,
            style: theme.titleSmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (area != null && area.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                area,
                style: theme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  AppBidiText(value, style: theme.bodyMedium),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static bool _has(String? value) => value != null && value.trim().isNotEmpty;
}
