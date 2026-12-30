import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';
import '../domain/rider_whatsapp.dart';
import 'rider_door_details.dart';
import 'rider_weight_label.dart';

/// One block of the order, in the one card the screen uses.
///
/// The screen used to draw two shapes: a single card for the cash and a grouped
/// card with hairlines for the stops, which read as two kinds of thing on a
/// phone. Every block is the same card now, with the same padding and the same
/// quiet heading.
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
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Text(
                title!,
                style: text.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            if (title != null) const SizedBox(height: AppSpacing.xs),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Vendor, branch and the way to the pickup.
class PickupSection extends StatelessWidget {
  const PickupSection({
    required this.order,
    required this.onCall,
    required this.onOpenMaps,
    super.key,
  });

  final RiderOrder order;

  /// Null hides the call button (no launcher in this build).
  final void Function(String phone)? onCall;

  /// Opens a link in the device: the stop's route, and the `wa.me` chat beside
  /// the call button. Null hides both (no launcher in this build).
  final void Function(Uri link)? onOpenMaps;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final text = Theme.of(context).textTheme;
    final phone = order.branchPhones.isEmpty ? null : order.branchPhones.first;
    final maps = order.branchMapsLink;
    final whatsApp = phone == null ? null : riderWhatsAppLink(phone);
    // Which button it is comes from the payload, not from the address text: a
    // pin routes to the door, an address is only searched for.
    final pinned = order.branchLocation != null;
    return OrderSection(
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
        const SizedBox(height: AppSpacing.sm),
        AppMapActions(
          directionsLabel: pinned
              ? l10n.riderDirections
              : l10n.riderFindAddress,
          callLabel: l10n.riderCallBranch,
          whatsAppLabel: l10n.riderWhatsapp,
          pinned: pinned,
          onDirections: maps == null || onOpenMaps == null
              ? null
              : () => onOpenMaps!(maps),
          onCall: phone == null || onCall == null ? null : () => onCall!(phone),
          // The chat goes through the same opener the route does, and a
          // number that cannot be put in international form draws no button:
          // the rule the call button already follows, no control that opens
          // nothing.
          onWhatsApp: whatsApp == null || onOpenMaps == null
              ? null
              : () => onOpenMaps!(whatsApp),
        ),
      ],
    );
  }
}

/// Customer name, address and the way to the drop.
class CustomerSection extends StatelessWidget {
  const CustomerSection({
    required this.order,
    required this.onCall,
    required this.onOpenMaps,
    super.key,
  });

  final RiderOrder order;

  /// Null hides the call button (no launcher in this build).
  final void Function(String phone)? onCall;

  /// Opens a link in the device: the stop's route, and the `wa.me` chat beside
  /// the call button. Null hides both.
  final void Function(Uri link)? onOpenMaps;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final phone = order.customerPhone;
    final maps = order.customerMapsLink;
    final whatsApp = phone == null ? null : riderWhatsAppLink(phone);
    final pinned = order.customerLocation != null;
    return OrderSection(
      title: l10n.riderCustomerSection,
      children: [
        // The customer's name is one column too, so it brings its own
        // direction whatever the screen's language is.
        if (order.customerName != null)
          AppBidiText(order.customerName!, style: text.titleMedium),
        // The digits are a left-to-right run in both languages, and the line
        // still sits at the column's start: a bare Text with a forced ltr
        // direction aligned to the left of an Arabic column, so the phone sat
        // under the name's right edge and far from it, on its own.
        if (phone != null) AppBidiText(phone),
        if (order.addressLine != null) AppBidiText(order.addressLine!),
        // The door: floor, flat, landmark and the customer's note (0156).
        DoorDetails(order: order),
        // An address saved without a map point (0175) is the one case where the
        // rider has no door to route to. The card says so in words and points
        // him at the phone, rather than leaving him to work it out from a
        // search button he has never had to use before.
        if (!pinned) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.riderNoPinCall,
            style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        AppMapActions(
          directionsLabel: pinned
              ? l10n.riderDirections
              : l10n.riderFindAddress,
          callLabel: l10n.riderCallCustomer,
          whatsAppLabel: l10n.riderWhatsapp,
          pinned: pinned,
          onDirections: maps == null || onOpenMaps == null
              ? null
              : () => onOpenMaps!(maps),
          onCall: phone == null || onCall == null ? null : () => onCall!(phone),
          // The chat goes through the same opener the route does, and a
          // number that cannot be put in international form draws no button:
          // the rule the call button already follows, no control that opens
          // nothing.
          onWhatsApp: whatsApp == null || onOpenMaps == null
              ? null
              : () => onOpenMaps!(whatsApp),
        ),
      ],
    );
  }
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
    return OrderSection(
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
                // How much of it he is collecting (0369, sent from 0380): the
                // bag at the counter is picked by this, so it sits under the
                // name and above the variant. A line sold by the piece has no
                // amount and draws nothing.
                // what ONE of them weighs: the line already starts with the
                // count, and the total would read as two of them at that
                // weight. A positive amount only - the model folds zero and
                // negative to null, and this is the second guard, for a line
                // built in code rather than read from a payload
                if (line.perUnitGrams case final grams? when grams > 0)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: AppSpacing.md,
                    ),
                    child: Text(
                      riderWeightLabel(l10n, grams),
                      style: text.bodySmall,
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
        // The customer's note for the whole order (0232, sent from 0234): what
        // they want the rider to know that is not about one dish.
        if (order.note != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.riderOrderNote, style: text.bodySmall),
                AppBidiText(order.note!, style: text.bodyMedium),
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
