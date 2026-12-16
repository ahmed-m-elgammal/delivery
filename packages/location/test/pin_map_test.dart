import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

void main() {
  testWidgets('with no map file configured the caller\'s fallback shows', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PinMap(
          pin: null,
          centre: const LocationFix(latitude: 31.1316, longitude: 33.7984),
          onPinChanged: (_) {},
          tilesUrl: '',
          unavailable: const Text('fallback'),
        ),
      ),
    );
    expect(find.text('fallback'), findsOneWidget);
  });
}
