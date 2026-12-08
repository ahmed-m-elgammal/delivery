import 'package:flutter_test/flutter_test.dart';
import 'package:location/src/presentation/map_first_tile_watch.dart';
import 'package:location/src/presentation/map_tile_loading_indicator.dart';
import 'package:material_ui/material_ui.dart';

const _bound = Duration(seconds: 10);

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(body: Stack(children: <Widget>[child])),
    );

Widget _watch({required bool arrived, required bool requested}) =>
    MapFirstTileWatch(
      firstTileArrived: arrived,
      anyTileRequested: requested,
      giveUpAfter: _bound,
    );

void main() {
  // No map, no tiles, no pixels: the state is two booleans and one bound, so it
  // is tested as such.
  testWidgets('a warm map never shows it, because it never asks for a tile',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(arrived: false, requested: false)));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
    await tester.pump(_bound * 2);
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('an outstanding fetch shows it at once and an arrival clears it',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(arrived: false, requested: true)));
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pumpWidget(_wrap(_watch(arrived: true, requested: true)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('a first request that arrives late still gets the spinner',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(arrived: false, requested: false)));
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
    await tester.pumpWidget(_wrap(_watch(arrived: false, requested: true)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
  });

  testWidgets('a fetch that never comes back is taken down by the bound',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(arrived: false, requested: true)));
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pump(_bound);
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('a tile that arrives before any request shows nothing',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(arrived: true, requested: true)));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });
}
