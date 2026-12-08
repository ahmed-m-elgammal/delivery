import 'package:flutter_test/flutter_test.dart';
import 'package:location/src/presentation/map_first_tile_watch.dart';
import 'package:location/src/presentation/map_tile_loading_indicator.dart';
import 'package:material_ui/material_ui.dart';

const _bound = Duration(seconds: 20);

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(body: Stack(children: <Widget>[child])),
    );

Widget _watch({
  required int outstanding,
  required bool arrived,
  bool userMoved = false,
}) =>
    MapFirstTileWatch(
      outstanding: outstanding,
      arrived: arrived,
      userMoved: userMoved,
      giveUpAfter: _bound,
    );

void main() {
  // No map, no tiles, no pixels: the state is a count, a flag and one backstop,
  // so it is tested as such.
  testWidgets('a warm map never shows it, because it never asks for a tile',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(outstanding: 0, arrived: false)));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
    await tester.pump(_bound * 2);
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('an outstanding fetch shows it at once and a tile clears it',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(outstanding: 8, arrived: false)));
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pumpWidget(_wrap(_watch(outstanding: 7, arrived: true)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  // The reviewer's case, and the reason this is a count: the first screen is
  // eight requests in one frame, so one transient failure must not take the
  // spinner down while seven tiles are still on the way.
  testWidgets('one failure among the first screen keeps it up', (tester) async {
    await tester.pumpWidget(_wrap(_watch(outstanding: 8, arrived: false)));
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pumpWidget(_wrap(_watch(outstanding: 7, arrived: false)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget,
        reason: 'seven requests are still in flight');
  });

  // A broken archive: every request fails, so nothing arrives and the count
  // reaches zero. Holding the spinner over a map that is throwing is the defect
  // this path exists for.
  testWidgets('the last request failing clears it', (tester) async {
    await tester.pumpWidget(_wrap(_watch(outstanding: 1, arrived: false)));
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pumpWidget(_wrap(_watch(outstanding: 0, arrived: false)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('a first request that arrives late still gets the spinner',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(outstanding: 0, arrived: false)));
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
    await tester.pumpWidget(_wrap(_watch(outstanding: 3, arrived: false)));
    await tester.pump();
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
  });

  testWidgets('a fetch that never comes back is taken down by the backstop',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(outstanding: 3, arrived: false)));
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
    await tester.pump(_bound);
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  // A warm open never reaches the provider, so nothing ever arrives and the
  // arrival flag stays false for the session. The spinner is for the initial
  // load, so the first pan's tiles must not put one over a drawn map.
  testWidgets('a map the user has moved shows nothing', (tester) async {
    await tester.pumpWidget(
      _wrap(_watch(outstanding: 2, arrived: false, userMoved: true)),
    );
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });

  testWidgets('a cold open still shows it before any gesture', (tester) async {
    await tester.pumpWidget(
      _wrap(_watch(outstanding: 8, arrived: false, userMoved: false)),
    );
    expect(find.byType(MapTileLoadingIndicator), findsOneWidget);
  });

  testWidgets('a tile that arrives before any request shows nothing',
      (tester) async {
    await tester.pumpWidget(_wrap(_watch(outstanding: 0, arrived: true)));
    expect(find.byType(MapTileLoadingIndicator), findsNothing);
  });
}
