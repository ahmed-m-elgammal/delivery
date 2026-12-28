import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';
import '../vendor_map_pin.dart';

/// The two things that sit on the map rather than being the map: the note that
/// says some shops are not on it, and one shop's marker.
///
/// Split out of the map body so that file keeps to the map itself - loading the
/// archive, the camera and the label plan - and each of these reads as what it
/// is.

/// Says how many shops have no point to draw, or sit outside the ground the
/// archive covers. Not a map failure, so it is a note and not an error.
class UnplacedNote extends StatelessWidget {
  const UnplacedNote({required this.count, required this.l10n, super.key});

  final int count;
  final CatalogLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Text(
          l10n.vendorMapUnplaced(count),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }
}

/// One shop's marker: a small status-ringed badge with its label.
///
/// The name is what a customer scans for and the badge is what they tap. The
/// plan decides where a name goes, and a pin outside the plan is a bare badge -
/// the chosen pin is in the plan too, first, rather than drawing its name over
/// everything else.
class VendorMapMarker extends StatelessWidget {
  const VendorMapMarker({
    required this.vendor,
    required this.selected,
    required this.slot,
    required this.labelWidth,
    super.key,
  });

  final Vendor vendor;
  final bool selected;

  /// Where this pin's name may draw; null keeps it a bare dot.
  final PinLabelSlot? slot;

  /// The width this shop's own name needs, so the plan can place it.
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    return VendorMapPin(
      label: vendor.name(Localizations.localeOf(context).languageCode),
      status: vendor.status,
      logoKey: vendor.logoKey,
      typeCode: vendor.typeCode,
      selected: selected,
      slot: slot,
      labelWidth: labelWidth,
    );
  }
}
