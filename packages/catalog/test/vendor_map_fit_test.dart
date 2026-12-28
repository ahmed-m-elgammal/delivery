import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:location/location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// Four shops in a town centre, through the real map: the camera fitted to
/// their points, the projection flutter_map actually uses, and the planner the
/// screen uses. This is the case that failed - one name out of four, and two
/// pins painted over each other - so it is the case worth asserting.
void main() {
  setUpAll(loadBrandFonts);

  // Arish town centre, a few hundred metres apart: two nearly on top of each
  // other, one to the south, one to the west.
  const shops = [
    (id: 'sultan', name: 'Sultan Grill House', lat: 31.1320, lon: 33.8020),
    (id: 'crepe', name: 'Crepe Corner', lat: 31.1326, lon: 33.8028),
    (id: 'abu-auf', name: 'Abu Auf', lat: 31.1312, lon: 33.8034),
    (id: 'zaghloul', name: 'Zaghloul Market', lat: 31.1305, lon: 33.8016),
  ];

  testWidgets('the map opens on the pins, and every shop keeps its name', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final pins = [
      for (final shop in shops)
        MapPin(
          id: shop.id,
          latitude: shop.lat,
          longitude: shop.lon,
          width: VendorMapPin.width,
          height: VendorMapPin.height,
        ),
    ];
    final controller = MapController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        home: FlutterMap(
          mapController: controller,
          options: MapOptions(
            initialCenter: pins.first.point,
            initialZoom: 14,
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints([
                for (final pin in pins) pin.point,
              ]),
              padding: const EdgeInsets.fromLTRB(56, 56, 56, 64),
              minZoom: 12,
              maxZoom: 17,
            ),
          ),
          children: const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final camera = controller.camera;
    final style = brandTestTheme().textTheme.labelSmall?.copyWith(
      fontWeight: AppFontWeights.semibold,
    );
    final onScreen = [
      for (var i = 0; i < shops.length; i++)
        PinOnScreen(
          id: shops[i].id,
          name: shops[i].name,
          at: camera.latLngToScreenOffset(pins[i].point),
          open: shops[i].id != 'abu-auf',
          selected: false,
        ),
    ];
    double widthOf(String name) {
      final painter = TextPainter(
        text: TextSpan(text: name, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: VendorMapPin.maxLabelWidth - 2 * AppSpacing.xs);
      return painter.width + 2 * AppSpacing.xs;
    }

    final input = pinClaims(onScreen, widthOf: widthOf);
    final plan = planPinLabels(input.claims, reserved: input.dots);
    // ignore: avoid_print
    print('fitted zoom: ${camera.zoom.toStringAsFixed(2)}');
    for (final shop in shops) {
      final at = camera.latLngToScreenOffset(
        pins.firstWhere((p) => p.id == shop.id).point,
      );
      // ignore: avoid_print
      print(
        '${shop.id}: at (${at.dx.toStringAsFixed(0)},'
        '${at.dy.toStringAsFixed(0)}) '
        'slot=${plan[shop.id] == null ? 'none' : PinLabelSlot.values[plan[shop.id]!]}',
      );
    }

    expect(
      camera.zoom,
      inInclusiveRange(12, 17),
      reason: 'the fitted zoom stays inside the clamp',
    );
    expect(
      plan.length,
      4,
      reason: 'every shop in a town centre keeps its name at the fitted zoom',
    );
  });
}
