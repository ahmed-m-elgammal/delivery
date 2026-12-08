import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';

/// A titled block of the order screen.
class OrderSection extends StatelessWidget {
  const OrderSection({this.title, required this.children, super.key});

  /// Null where the section's own first line already names it: a label over a
  /// line that says the same word is a stutter, not a heading.
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null)
              Text(
                title!,
                style: text.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// One block inside a shared card: a small heading and its lines, with no
/// border of its own. Three bordered boxes stacked down a 320-wide screen read
/// as three unrelated things; one card with hairlines reads as one order.
class OrderBlock extends StatelessWidget {
  const OrderBlock({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: text.labelMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ...children,
      ],
    );
  }
}

/// The card that holds the blocks of one order, a hairline between them.
class OrderGroup extends StatelessWidget {
  const OrderGroup({required this.blocks, super.key});

  final List<Widget> blocks;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      if (i > 0) {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Divider(height: AppSize.hairline),
        ));
      }
      children.add(blocks[i]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      // stretch, not centre: each block then starts at the screen's own start
      // edge in both languages instead of floating in the middle of the card
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

/// Vendor, branch and the call button for the branch.
class PickupSection extends StatelessWidget {
  const PickupSection({required this.order, required this.onCall, super.key});

  final RiderOrder order;

  /// Null hides the call button (no launcher in this build).
  final void Function(String phone)? onCall;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final text = Theme.of(context).textTheme;
    final phone = order.branchPhones.isEmpty ? null : order.branchPhones.first;
    return OrderBlock(
      title: l10n.riderVendorSection,
      children: [
        // One name column, both languages: on an Arabic screen a vendor called
        // `30 Cafe` otherwise reads as `Cafe 30`, because the leading number is
        // a run of its own. Same rule the two addresses follow below.
        AppBidiText(order.vendorName(locale), style: text.titleMedium),
        // A branch called `9 Maadi` otherwise reads as `Maadi 9`.
        if (order.branchName != null) AppBidiText(order.branchName!),
        // Free text: a Latin street reads left to right inside an Arabic
        // screen, or `9 Road 233` comes out as `Road 233 9`.
        if (order.branchAddress != null) AppBidiText(order.branchAddress!),
        if (phone != null && onCall != null)
          CallButton(
            label: l10n.riderCallBranch,
            onPressed: () => onCall!(phone),
          ),
      ],
    );
  }
}

/// Customer name, address and the call button for the customer.
class CustomerSection extends StatelessWidget {
  const CustomerSection({required this.order, required this.onCall, super.key});

  final RiderOrder order;

  /// Null hides the call button (no launcher in this build).
  final void Function(String phone)? onCall;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final phone = order.customerPhone;
    return OrderBlock(
      title: l10n.riderCustomerSection,
      children: [
        // The customer's name is one column too, so it brings its own
        // direction whatever the screen's language is.
        if (order.customerName != null)
          AppBidiText(order.customerName!, style: text.titleMedium),
        if (phone != null) Text(phone, textDirection: TextDirection.ltr),
        if (order.addressLine != null) AppBidiText(order.addressLine!),
        if (phone != null && onCall != null)
          CallButton(
            label: l10n.riderCallCustomer,
            onPressed: () => onCall!(phone),
          ),
      ],
    );
  }
}

class CallButton extends StatelessWidget {
  const CallButton({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    // A quiet call affordance under the name it dials: an outlined pill here
    // was as loud as the screen's one action, and two of them sat on the same
    // screen. The icon plus the words plus a 48px target keep it findable.
    // Start-aligned, not centred: a button that floats in the middle of a
    // 320-wide block reads as decoration, and in Arabic it has to sit on the
    // right edge with the name it dials.
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: AppButton(
        label: label,
        kind: AppButtonKind.text,
        leading: const Icon(Icons.call_rounded, size: AppIconSize.meta),
        onPressed: onPressed,
      ),
    ),
  );
}

/// What is in this bag.
class ItemsSection extends StatelessWidget {
  const ItemsSection({required this.order, super.key});

  final RiderOrder order;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final ar = locale == 'ar';
    final text = Theme.of(context).textTheme;
    return OrderBlock(
      title: l10n.riderItemsSection,
      children: [
        for (final line in order.lines)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.riderItemLine(
                    AppNumberFormat.integer(line.quantity, locale),
                    ar ? line.nameAr : line.nameEn,
                  ),
                ),
                if ((ar ? line.variantAr : line.variantEn) != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: AppSpacing.md,
                    ),
                    child: Text(
                      ar ? line.variantAr! : line.variantEn!,
                      style: text.bodySmall,
                    ),
                  ),
                // The customer's own words: same free text as an address.
                if (line.note != null)
                  AppBidiText(line.note!, style: text.bodySmall),
              ],
            ),
          ),
      ],
    );
  }
}

/// What the rider asks for at the door, with the breakdown under it.
///
/// The food cash is per part (0084: cash_piasters never carries the fee) and
/// the delivery fee is the order's, collected once, on whichever part is
/// delivered first (rules-v1 Q5, 0060). The headline is the number he says out
/// loud. Nothing computes it yet: `cash_to_collect_piasters` has no producer,
/// so this shows the food cash, which is exact, with a line saying the fee is
/// collected with the first part delivered. Once a migration computes the
/// field, the headline becomes the total, the food plus the fee when this is
/// the only part left and the food alone once the fee was collected, and the
/// fee line stays for the case where another part could still be delivered
/// first. That case is the ledger deciding at delivery time; naming the carrier
/// earlier would need a fee write at cancel time (a money-rules change, not
/// made here).
class CashSection extends StatelessWidget {
  const CashSection({required this.order, super.key});

  final RiderOrder order;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    String egp(int p) =>
        l10n.riderAmountEgp(AppNumberFormat.egpFromPiasters(p, locale));
    return OrderSection(
      // No heading: the first line already says what the cash is.
      children: [
        Text(
          order.cashToCollectPiasters == null
              ? l10n.riderFoodCash
              : l10n.riderCashToCollect,
        ),
        Text(
          egp(order.cashToCollectPiasters ?? order.cashPiasters),
          key: const Key('rider_cash_headline'),
          style: text.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        // With no total the headline is already the food, and the fee line
        // below says where the fee goes: no second food line.
        if (order.cashToCollectPiasters != null) ...[
          Text(
            l10n.riderFoodLine(egp(order.cashPiasters)),
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          Text(
            l10n.riderDeliveryFee(egp(order.deliveryFeePiasters)),
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
        Text(
          order.deliveryFeeCollected
              ? l10n.riderDeliveryFeeCollected
              : order.cashToCollectPiasters == null
              ? l10n.riderFeeWithFirst(egp(order.deliveryFeePiasters))
              : l10n.riderDeliveryFeeNote,
          key: const Key('rider_fee_note'),
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
