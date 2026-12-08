import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// A tap on the credit must open the licence and stop there. If it reached the
/// map, the map would treat it as a tap-to-place, move the camera to the
/// credit's corner and arm the pin on a point nobody chose.
void main() {
  testWidgets('the credit takes its own tap and the map never sees it', (
    tester,
  ) async {
    var mapTaps = 0;
    var creditTaps = 0;
    await tester.pumpWidget(
      MaterialApp(

        home: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => mapTaps++,
                child: const SizedBox.expand(),
              ),
            ),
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
    await tester.tap(find.text('© OpenStreetMap contributors'));
    await tester.pumpAndSettle();
    expect(creditTaps, 1);
    expect(mapTaps, 0);
  });
}
