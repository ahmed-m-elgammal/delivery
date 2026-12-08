import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// A tap on the map must reach the map.
///
/// The credit is a child of the map, and SimpleAttributionLayer returns an Align
/// that fills it. Anything wrapped around the credit that takes taps therefore
/// covers every pixel of the map: a tap anywhere opens the licence page instead
/// of placing the point, and the confirm button can never be armed by a tap.
/// An outer GestureDetector here did exactly that once, and no test that only
/// inspected the credit could see it, because the damage is to the widget
/// underneath. These tests use a real FlutterMap and real tap gestures, so a
/// widget sitting over the map shows up as a missing tap on the map itself.
void main() {
  /// flutter_map decides a tap only after its double-tap window closes, so the
  /// gesture has to be followed by more than that window before it is counted.
  Future<void> tapAndWait(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> pumpMap(
    WidgetTester tester, {
    required void Function() onMapTap,
    required void Function() onCreditTap,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlutterMap(
            options: MapOptions(
              initialCenter: const LatLng(31.1316, 33.7984),
              initialZoom: 12,
              onTap: (tapPosition, point) => onMapTap(),
            ),
            children: [
              MapCredit(
                text: '© OpenStreetMap contributors',
                onOpen: onCreditTap,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('a tap on the map reaches the map and not the credit', (
    tester,
  ) async {
    var mapTaps = 0;
    var creditTaps = 0;
    await pumpMap(
      tester,
      onMapTap: () => mapTaps++,
      onCreditTap: () => creditTaps++,
    );
    final map = tester.getRect(find.byType(FlutterMap));
    await tapAndWait(
      tester,
      Offset(map.left + map.width * 0.3, map.top + map.height * 0.4),
    );
    expect(mapTaps, 1, reason: 'the map must see a tap away from the credit');
    expect(creditTaps, 0, reason: 'the credit must not open from a map tap');
  });

  testWidgets('a tap on the credit text opens the licence and leaves the map', (
    tester,
  ) async {
    var mapTaps = 0;
    var creditTaps = 0;
    await pumpMap(
      tester,
      onMapTap: () => mapTaps++,
      onCreditTap: () => creditTaps++,
    );
    final credit = tester.getRect(find.text('© OpenStreetMap contributors'));
    await tapAndWait(tester, credit.center);
    expect(
      creditTaps,
      1,
      reason: 'the credit text is still a link to the licence',
    );
    expect(mapTaps, 0, reason: 'a tap on the credit must not move the map');
  });
}
