import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';
import 'rider_order_sections.dart';
import 'rider_stop_action_button.dart';

/// Who the bag goes to: the name, the phone, the street line, and the four
/// parts of the door the customer typed at checkout (0156) - the floor, the
/// flat, the building it is next to and their own note.
///
/// Everything here except the two labels is the customer's own text, so each
/// line keeps its own direction (AppBidiText): a Latin street or a Latin
/// landmark reads left to right inside an Arabic screen instead of coming out
/// reversed.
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

  /// Opens a link in the device's maps app; null hides the maps button.
  final void Function(Uri link)? onOpenMaps;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final phone = order.customerPhone;
    final maps = order.customerMapsLink;
    final pinned = order.customerLocation != null;
    // One line, the way it is said at a door: "floor 3, flat 7, next to the
    // pharmacy". The floor and the flat carry a localized label; the landmark
    // is the customer's own words and needs none. A part the customer left
    // blank is null on the card, so it never draws an empty row.
    final details = [
      if (order.addressFloor != null)
        l10n.riderAddressFloor(order.addressFloor!),
      if (order.addressApartment != null)
        l10n.riderAddressApartment(order.addressApartment!),
      if (order.addressLandmark != null) order.addressLandmark!,
    ];
    final note = order.addressNote;
    return OrderBlock(
      title: l10n.riderCustomerSection,
      children: [
        // The customer's name is one column too, so it brings its own
        // direction whatever the screen's language is.
        if (order.customerName != null)
          AppBidiText(order.customerName!, style: text.titleMedium),
        if (phone != null) Text(phone, textDirection: TextDirection.ltr),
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
/// not the app talking. It is set apart from the lines above so a rider reads
/// it as something the customer wrote, not as an instruction from the
/// platform.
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
