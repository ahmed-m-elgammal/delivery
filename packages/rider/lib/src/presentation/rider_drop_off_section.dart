import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';
import 'rider_order_sections.dart';
import 'rider_stop_action_button.dart';

/// Who the bag goes to.
///
/// Before pickup it is one dimmed row: the name, a line saying the address and
/// the number open once the food is in his hand, and the call button, which is
/// the only way to the number. The drop-off is the second half of the job, and
/// it used to sit at the same weight as the pickup he is standing in front of
/// (Ali's review, 9 Dec). Past pickup it opens into the full block.
///
/// The number itself is never printed, in either state: it sits behind the call
/// button, so a rider cannot read a customer's line off the screen by accident
/// and cannot misdial it either.
class DropOffSection extends StatelessWidget {
  const DropOffSection({
    required this.order,
    required this.onCall,
    required this.onOpenMaps,
    required this.locked,
    super.key,
  });

  final RiderOrder order;

  /// Null hides the call button (no launcher in this build).
  final void Function(String phone)? onCall;

  /// Opens a link in the device's maps app; null hides the maps button.
  final void Function(Uri link)? onOpenMaps;

  /// True until the bag is picked up: the address stays shut and the row is
  /// quiet.
  final bool locked;

  @override
  Widget build(BuildContext context) => locked
      ? _LockedDropOff(order: order, onCall: onCall)
      : _OpenDropOff(order: order, onCall: onCall, onOpenMaps: onOpenMaps);
}

/// The drop-off before pickup: a name at the pickup's edge, a line that says
/// when the rest opens, and the call button alone.
class _LockedDropOff extends StatelessWidget {
  const _LockedDropOff({required this.order, required this.onCall});

  final RiderOrder order;
  final void Function(String phone)? onCall;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final phone = order.customerPhone;
    final name = order.customerName;
    return OrderSection(
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                children: [
                  Text(
                    l10n.riderCustomerSection,
                    style: text.labelMedium?.copyWith(color: muted),
                  ),
                  // The name is dimmed, not hidden (Ali, 9 Dec): a rider
                  // still knows who he is delivering to.
                  if (name != null)
                    AppBidiText(
                      name,
                      style: text.titleMedium?.copyWith(color: muted),
                    ),
                ],
              ),
            ),
            if (phone != null && onCall != null)
              Semantics(
                button: true,
                label: l10n.riderCallCustomer,
                child: AppIconButton(
                  icon: Icons.call_rounded,
                  background: AppColors.primarySoft,
                  onTap: () => onCall!(phone),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Icon(Icons.lock_outline_rounded, size: AppIconSize.meta, color: muted),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                l10n.riderDropLockedNote,
                style: text.bodySmall?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The drop-off once the food is in the bag: who, where, and the two ways to
/// the door.
class _OpenDropOff extends StatelessWidget {
  const _OpenDropOff({
    required this.order,
    required this.onCall,
    required this.onOpenMaps,
  });

  final RiderOrder order;
  final void Function(String phone)? onCall;
  final void Function(Uri link)? onOpenMaps;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final phone = order.customerPhone;
    final maps = order.customerMapsLink;
    final pinned = order.customerLocation != null;
    // The four parts of the door the customer typed at checkout (0156). One
    // line, the way it is said at a door: "floor 3, flat 7, next to the
    // pharmacy". The floor and the flat carry a localized label; the landmark
    // is the customer's own words and needs none. A part left blank is null on
    // the card, so it never draws an empty row.
    final details = [
      if (order.addressFloor != null)
        l10n.riderAddressFloor(order.addressFloor!),
      if (order.addressApartment != null)
        l10n.riderAddressApartment(order.addressApartment!),
      if (order.addressLandmark != null) order.addressLandmark!,
    ];
    final note = order.addressNote;
    return OrderSection(
      title: l10n.riderCustomerSection,
      children: [
        // The customer's name is one column too, so it brings its own
        // direction whatever the screen's language is.
        if (order.customerName != null)
          AppBidiText(order.customerName!, style: text.titleMedium),
        if (order.addressLine != null) AppBidiText(order.addressLine!),
        if (details.isNotEmpty)
          AppBidiText(details.join(' · '), style: text.bodyMedium),
        if (note != null) _CustomerNote(note: note),
        if (phone != null && onCall != null)
          StopActionButton(
            icon: Icons.call_rounded,
            label: l10n.riderCallCustomer,
            onPressed: () => onCall!(phone),
          ),
        if (maps != null && onOpenMaps != null)
          StopActionButton(
            icon: pinned ? Icons.directions_rounded : Icons.search_rounded,
            label: pinned ? l10n.riderDirections : l10n.riderFindAddress,
            onPressed: () => onOpenMaps!(maps),
          ),
      ],
    );
  }
}

/// The customer's own words for the door, in the one box on the card that is
/// not the app talking, so a rider reads it as something the customer wrote
/// rather than as an instruction from the platform.
class _CustomerNote extends StatelessWidget {
  const _CustomerNote({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: AppBidiText(note, style: Theme.of(context).textTheme.bodySmall),
      ),
    );
  }
}
