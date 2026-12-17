import 'package:catalog/catalog.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// A tap on the map opens the shop that was tapped, not the one drawn last.
///
/// The defect this covers: every marker was a 120 x 52 box centred on its point
/// and took the tap across the whole box, so two shops near each other had
/// overlapping targets and the later one won. Tapping Crepe Corner opened Abu
/// Auf, sixty metres away, with Abu Auf's real name and fee on the card.
///
/// These pump a real map with the screen's own tap handler and marker layer -
/// no tiles, because a tap has nothing to do with tiles - and tap each pin's
/// own point.
void main() {
  setUpAll(loadBrandFonts);

  // two shops about sixty metres apart, which at a zoom that holds a town is
  // three pixels on screen
  const pins = [
    MapPin(
      id: 'crepe',
      latitude: 31.1320,
      longitude: 33.8020,
      width: VendorMapPin.width,
      height: VendorMapPin.height,
    ),
    MapPin(
      id: 'abu-auf',
      latitude: 31.13254,
      longitude: 33.8020,
      width: VendorMapPin.width,
      height: VendorMapPin.height,
    ),
  ];

  Future<List<String>> tapsAt(WidgetTester tester, List<MapPin> at) async {
    final opened = <String>[];
    final controller = MapController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        home: SizedBox(
          width: 400,
          height: 400,
          child: FlutterMap(
            mapController: controller,
            options: MapOptions(
              initialCenter: pins.first.point,
              initialZoom: 13,
              onTap: pinTapHandler(
                pins: pins,
                controller: controller,
                onPinTap: opened.add,
              ),
            ),
            children: [
              MapPinsLayer(
                pins: pins,
                builder: (pin, labelled) => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final origin = tester.getTopLeft(find.byType(FlutterMap));
    final camera = controller.camera;
    for (final pin in at) {
      await tester.tapAt(origin + camera.latLngToScreenOffset(pin.point));
      // the two points are pixels apart, so two taps in quick succession would
      // be a double tap (zoom) rather than two taps
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }
    return opened;
  }

  testWidgets('a tap on each pin opens its own shop', (tester) async {
    final opened = await tapsAt(tester, pins);
    expect(opened, ['crepe', 'abu-auf']);
  });

  testWidgets('the two points really are three pixels apart on screen', (
    tester,
  ) async {
    final controller = MapController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        home: SizedBox(
          width: 400,
          height: 400,
          child: FlutterMap(
            mapController: controller,
            options: MapOptions(
              initialCenter: pins.first.point,
              initialZoom: 13,
            ),
            children: const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final camera = controller.camera;
    final gap =
        (camera.latLngToScreenOffset(pins[0].point) -
                camera.latLngToScreenOffset(pins[1].point))
            .distance;
    expect(
      gap,
      inInclusiveRange(2, 6),
      reason: 'at the old fixed opening zoom, these two are about three '
          'pixels apart - the case that opened the wrong shop',
    );
  });

  testWidgets('a tap on the empty map opens nothing', (tester) async {
    final opened = await tapsAt(tester, const [
      // a kilometre away: the map, not a shop
      MapPin(
        id: 'nowhere',
        latitude: 31.1420,
        longitude: 33.8120,
        width: 1,
        height: 1,
      ),
    ]);
    expect(opened, isEmpty);
  });
}
