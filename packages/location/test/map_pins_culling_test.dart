import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/src/presentation/map_pins_view.dart';

/// Arish: where the map opens in these tests.
const _centre = LatLng(31.1316, 33.7984);

List<MapPin> _pins() => const [
  MapPin(id: 'near-1', latitude: 31.1316, longitude: 33.7984),
  MapPin(id: 'near-2', latitude: 31.1320, longitude: 33.7990),
  MapPin(id: 'near-3', latitude: 31.1300, longitude: 33.7970),
  MapPin(id: 'far-1', latitude: 30.0444, longitude: 31.2357),
  MapPin(id: 'far-2', latitude: 30.0500, longitude: 31.2400),
];

Widget _map({double zoom = 14}) => MaterialApp(
  home: FlutterMap(
    options: MapOptions(initialCenter: _centre, initialZoom: zoom),
    children: [MapPinsLayer(pins: _pins())],
  ),
);

void main() {
  testWidgets('only the pins the screen can show are built', (tester) async {
    await tester.pumpWidget(_map());

    expect(find.byKey(const ValueKey<String>('near-1')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('near-2')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('near-3')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('far-1')),
      findsNothing,
      reason: 'a shop 300 km away costs nothing while it is off screen',
    );
    expect(find.byKey(const ValueKey<String>('far-2')), findsNothing);
  });

  testWidgets('a camera that holds every pin still draws every pin', (
    tester,
  ) async {
    await tester.pumpWidget(_map(zoom: 7));

    for (final id in ['near-1', 'near-2', 'near-3', 'far-1', 'far-2']) {
      expect(
        find.byKey(ValueKey<String>(id)),
        findsOneWidget,
        reason: '$id is inside the viewport, so culling must keep it',
      );
    }
  });

  testWidgets('a pin just outside the edge is drawn before it shows', (
    tester,
  ) async {
    // one pin a hair south of the bottom edge: within the margin, so it is
    // built now rather than appearing as a pop the moment it crosses over
    const justOutside = MapPin(
      id: 'edge',
      latitude: 31.1280,
      longitude: 33.7984,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: FlutterMap(
          options: MapOptions(initialCenter: _centre, initialZoom: 15),
          children: const [
            MapPinsLayer(pins: [justOutside]),
          ],
        ),
      ),
    );

    expect(find.byKey(const ValueKey<String>('edge')), findsOneWidget);
  });
}
