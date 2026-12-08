import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// A tap on the credit must open the licence and stop there. In the real tree
/// the credit is a child of FlutterMap, so the map's own recognizer is an
/// ancestor and the question is which one wins the gesture arena: if the map
/// wins, the tap becomes a tap-to-place, the camera moves to the credit's
/// corner and the pin is armed on a point nobody chose. This pumps a real
/// FlutterMap, not a stand-in behind the credit.
void main() {
  testWidgets('the credit takes its own tap and the map never sees it', (
    tester,
  ) async {
    var mapTaps = 0;
    var creditTaps = 0;
    final controller = MapController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: FlutterMap(
          mapController: controller,
          options: MapOptions(
            initialCenter: const LatLng(31.1316, 33.7984),
            initialZoom: 12,
            onTap: (_, _) => mapTaps++,
          ),
          children: [
            Align(
              alignment: Alignment.bottomRight,
              child: MapCredit(
                text: '© OpenStreetMap contributors',
                onOpen: () => creditTaps++,
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = controller.camera.center;
    await tester.tap(find.text('© OpenStreetMap contributors'));
    await tester.pumpAndSettle();
    expect(creditTaps, 1);
    expect(mapTaps, 0);
    expect(controller.camera.center, before);
  });
}
