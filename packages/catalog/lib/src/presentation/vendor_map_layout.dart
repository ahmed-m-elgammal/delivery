import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';

import '../domain/vendor.dart';
import 'vendor_map_label_planner.dart';
import 'vendor_map_pin.dart';

/// The map's pin and label layout: both read the same camera and the same
/// vendor list, so they live together apart from the map body that owns them.
List<MapPin> vendorMapPins({
  required List<Vendor> pinned,
  required String? selectedId,
}) {
  final ordered = [
    for (final vendor in pinned)
      if (vendor.id != selectedId) vendor,
    for (final vendor in pinned)
      if (vendor.id == selectedId) vendor,
  ];
  return [
    for (final vendor in ordered)
      MapPin(
        id: vendor.id,
        latitude: vendor.latitude!,
        longitude: vendor.longitude!,
        width: VendorMapPin.width,
        height: VendorMapPin.height,
      ),
  ];
}

/// What the label planner decided for one camera frame.
typedef VendorMapLabels = ({
  Set<String> shown,
  Map<String, PinLabelSlot> slots,
  Map<String, double> widths,
});

/// Measures every pinned shop's name and plans where the names fit.
VendorMapLabels layoutVendorLabels({
  required BuildContext context,
  required MapCamera camera,
  required List<Vendor> pinned,
  required String? selectedId,
  required double maxPinWidth,
}) {
  final style = labelStyle(context);
  final language = Localizations.localeOf(context).languageCode;
  final direction = Directionality.of(context);
  final scaler = MediaQuery.textScalerOf(context);
  double widthOf(String name) {
    final painter = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: direction,
      maxLines: 1,
      textScaler: scaler,
    )..layout(maxWidth: maxPinWidth - 2 * AppSpacing.xs);
    return painter.width + 2 * AppSpacing.xs;
  }

  final widths = <String, double>{};
  final onScreen = <PinOnScreen>[];
  for (final vendor in pinned) {
    final name = vendor.name(language);
    widths[vendor.id] = widthOf(name);
    onScreen.add(
      PinOnScreen(
        id: vendor.id,
        name: name,
        at: camera.latLngToScreenOffset(
          LatLng(vendor.latitude!, vendor.longitude!),
        ),
        open: !vendor.isClosed,
        selected: vendor.id == selectedId,
      ),
    );
  }
  final input = pinClaims(onScreen, widthOf: widthOf);
  final plan = planPinLabels(input.claims, reserved: input.dots);
  return (
    shown: plan.keys.toSet(),
    slots: {
      for (final entry in plan.entries)
        entry.key: PinLabelSlot.values[entry.value],
    },
    widths: widths,
  );
}
