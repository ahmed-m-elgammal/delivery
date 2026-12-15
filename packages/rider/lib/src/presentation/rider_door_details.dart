import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';

/// The door itself, as the customer typed it at checkout (0156): the floor, the
/// flat, the building beside it and the note for the rider.
///
/// The street line above this says which building. It does not say which door,
/// and a rider standing at the gate with a bag of food needs the floor and the
/// flat to finish the job. The four parts sit in their own box under the
/// address so they read as one thing - how to get in - rather than as more
/// address, and the customer's note is set apart inside it: it is the one part
/// of the card that is a message rather than a field.
///
/// Each part is drawn only when the card carries it, which is what a pickup
/// order, an address saved before 0156 and a customer who left a box blank all
/// look like. Nothing here is invented for a missing part.
class DoorDetails extends StatelessWidget {
  const DoorDetails({required this.order, super.key});

  final RiderOrder order;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final floor = order.addressFloor;
    final flat = order.addressApartment;
    final landmark = order.addressLandmark;
    final note = order.addressNote;
    if (floor == null && flat == null && landmark == null && note == null) {
      return const SizedBox.shrink();
    }
    final muted = text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    return Container(
      key: const Key('rider_door_details'),
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The two short fields share a line: they are one fact (which door)
          // and two lines of them would push the note off the fold. Wrap, not
          // Row, so a long floor such as "ground floor, back building" falls
          // under the flat instead of being squeezed.
          if (floor != null || flat != null)
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                if (floor != null)
                  AppBidiText(
                    l10n.riderDoorFloor(floor),
                    style: text.bodyLarge,
                  ),
                if (flat != null)
                  AppBidiText(l10n.riderDoorFlat(flat), style: text.bodyLarge),
              ],
            ),
          // The landmark is the customer's own words ("next to El Nour
          // pharmacy"), so it takes its own direction inside an Arabic screen
          // like every other free text on this card.
          if (landmark != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: AppBidiText(
                l10n.riderDoorLandmark(landmark),
                style: text.bodyMedium,
              ),
            ),
          if (note != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Divider(height: AppSize.hairline),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.sticky_note_2_rounded,
                  size: AppIconSize.meta,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.riderDoorNote, style: muted),
                      AppBidiText(note, style: text.bodyLarge),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
