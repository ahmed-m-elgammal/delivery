import 'package:material_ui/material_ui.dart';

import '../../domain/vendor.dart';
import '../vendor_map_pin.dart';

/// The thing that sits on the map rather than being the map: one shop's marker.
///
/// Split out of the map body so that file keeps to the map itself - loading the
/// archive, the camera and the label plan - and this reads as what it is.
///
/// A note that said how many shops the map could not place used to live here.
/// It is gone: that is the platform's gap, and the customer can do nothing with
/// the number (Ali, 29 Dec 2026).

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
