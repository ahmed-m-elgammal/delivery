import 'package:flutter_test/flutter_test.dart';
import 'package:location/src/presentation/map_first_tile_watch.dart';
import 'package:location/src/presentation/map_tile_loading_indicator.dart';
import 'package:material_ui/material_ui.dart';

const _delay = Duration(milliseconds: 250);
const _idle = Duration(milliseconds: 1200);
const _bound = Duration(seconds: 10);
const _past = Duration(milliseconds: 20);

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(body: Stack(children: <Widget>[child])),
    );

Widget _watch({required bool arrived, required bool requested}) =>
    MapFirstTileWatch(
      firstTileArrived: arrived,
      anyTileRequested: requested,
      appearAfter: _delay,
      idleAfter: _idle,
      giveUpAfter: _bound,
    );

void main() {
  // No map, no tiles, no pixels: the two states are time and two booleans, so
  // they are tested as such.
  testWidgets('a tile that beats the delay never shows the spinner',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(arrived: false, requested: true)));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
    await tester.pumpWidget(_wrap(_watch(arrived: true, requested: true)));
    await tester.pump(_delay * 2);
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('a map that asked and got nothing shows it, and the bound clears it',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(arrived: false, requested: true)));
    await tester.pump(_delay + _past);
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pump(_bound);
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('a map that never asked for a tile does not keep the spinner',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(arrived: false, requested: false)));
    await tester.pump(_delay + _past);
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pump(_idle);
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('an arrival after it appeared clears it at once', (tester) async {
    await tester.pumpWidget(_wrap(_watch(arrived: false, requested: true)));
    await tester.pump(_delay + _past);
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pumpWidget(_wrap(_watch(arrived: true, requested: true)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });
}
