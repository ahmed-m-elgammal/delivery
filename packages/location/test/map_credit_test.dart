import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// The credit lives inside the map, and SimpleAttributionLayer returns an Align
/// that fills it. Anything wrapped around the credit that takes taps therefore
/// covers every pixel of the map: a tap anywhere would open the licence page
/// instead of placing the point, and the confirm button could never be armed by
/// a tap. That is exactly what an outer GestureDetector here did once.
///
/// These tests stand a tap recorder in for the map, because the point is where
/// the credit's own hit area ends: a tap away from the text must reach what is
/// behind it, and a tap on the text must open the licence and nothing else.
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required void Function() onBehind,
    required void Function() onOpen,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onBehind,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned.fill(
              child: MapCredit(
                text: '© OpenStreetMap contributors',
                onOpen: onOpen,
              ),
            ),
          ],
        ),
      ),
    );
  }

  testWidgets('the credit does not cover the map', (tester) async {
    var behind = 0;
    var credit = 0;
    await pump(tester, onBehind: () => behind++, onOpen: () => credit++);
    // the top left of the map, far from the credit's corner
    await tester.tapAt(const Offset(40, 40));
    await tester.pumpAndSettle();
    expect(behind, 1, reason: 'a tap away from the credit must reach the map');
    expect(credit, 0, reason: 'the credit must not open from across the map');
  });

  testWidgets('a tap on the credit text opens the licence', (tester) async {
    var behind = 0;
    var credit = 0;
    await pump(tester, onBehind: () => behind++, onOpen: () => credit++);
    await tester.tap(find.text('© OpenStreetMap contributors'));
    await tester.pumpAndSettle();
    expect(credit, 1);
    expect(behind, 0);
  });
}
