import 'package:flutter_test/flutter_test.dart';
import 'package:location/src/presentation/map_first_tile_watch.dart';
import 'package:location/src/presentation/map_tile_loading_indicator.dart';
import 'package:material_ui/material_ui.dart';

const _bound = Duration(seconds: 20);

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(body: Stack(children: <Widget>[child])),
    );

Widget _watch({required bool settled, required bool requested}) =>
    MapFirstTileWatch(
      firstTileSettled: settled,
      anyTileRequested: requested,
      giveUpAfter: _bound,
    );

void main() {
  // No map, no tiles, no pixels: the state is two booleans and one backstop, so
  // it is tested as such.
  testWidgets('a warm map never shows it, because it never asks for a tile',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(settled: false, requested: false)));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
    await tester.pump(_bound * 2);
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('an outstanding fetch shows it at once and a tile clears it',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(settled: false, requested: true)));
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pumpWidget(_wrap(_watch(settled: true, requested: true)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  // A failed first fetch is not an arrival - nothing was drawn - but it is the
  // end of the wait, and holding the spinner over a map that is throwing is the
  // defect this covers.
  testWidgets('a failed first fetch clears it too', (tester) async {
    await tester.pumpWidget(_wrap(_watch(settled: false, requested: true)));
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pumpWidget(_wrap(_watch(settled: true, requested: true)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('a first request that arrives late still gets the spinner',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(settled: false, requested: false)));
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
    await tester.pumpWidget(_wrap(_watch(settled: false, requested: true)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
  });

  testWidgets('a fetch that never comes back is taken down by the backstop',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(settled: false, requested: true)));
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pump(_bound);
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('a tile that arrives before any request shows nothing',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(settled: true, requested: true)));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });
}
