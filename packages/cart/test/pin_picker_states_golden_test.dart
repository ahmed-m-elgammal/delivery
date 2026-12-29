import 'dart:async';
import 'dart:typed_data';

import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

/// The picker's four map states, in both languages, at a phone's size.
///
/// They are captured together on purpose. The point of the change was that the
/// wait, the missing map, the failed one and the point outside the map's
/// coverage read as one screen in four moods rather than four different
/// screens, and that none of them strands the customer: the two buttons under
/// the map work in all four, and when the map cannot be drawn a third one goes
/// back to the address form. A picture is the only way to check the first of
/// those, and the assertions below check the second.

/// The point the picker's screenshots open on, as a test's own fixture: the app
/// no longer names one, so a test that needs a saved point says so itself.
const _savedPoint = LocationFix(latitude: 31.1316, longitude: 33.7984);

/// A point on ground the archive was never cut over: the customer is in Cairo,
/// the map file is a North Sinai extract.
const _outsidePoint = LocationFix(latitude: 30.0444, longitude: 31.2357);

class _NoTiles implements VectorTileProvider {
  @override
  Future<Uint8List> provide(TileIdentity tile) => Completer<Uint8List>().future;

  @override
  int get maximumZoom => 15;

  @override
  int get minimumZoom => 0;

  @override
  TileOffset get tileOffset => TileOffset.DEFAULT;

  @override
  TileProviderType get type => TileProviderType.vector;
}

/// The archive the app opens, with the box its header states.
Future<MapArchive> _covered(String url) async => MapArchive(
  provider: _NoTiles(),
  close: () async {},
  coverage: MapCoverage.northSinai,
);

class _NoFix implements LocationService {
  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

const _tiles = 'https://tiles.example/planet.pmtiles';

Future<MapArchive> _never(String url) => Completer<MapArchive>().future;

Future<MapArchive> _throws(String url) async => throw StateError('no archive');

void main() {
  setUpAll(loadBrandFonts);
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  Future<void> pumpPicker(
    WidgetTester tester,
    Locale locale, {
    required String tilesUrl,
    MapArchiveOpen? open,
    LocationFix? initial = _savedPoint,
    Size size = const Size(1170, 2532),
    double ratio = 3.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    final vm = PinPickerViewModel(
      locationService: _NoFix(),
      initial: initial,
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...LocationLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => PinPickerScreen(
                      locationService: _NoFix(),
                      viewModel: vm,
                      tilesUrl: tilesUrl,
                      openArchive: open,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    // pushed, not the home screen: the app bar's back arrow is part of what the
    // customer sees, and 400 ms both finishes the push and lets the spinner draw
    // an arc rather than the single dot its first frame is
    await tester.tap(find.text('open'));
    await tester.pump();
    // long enough that the push is over whatever the route's duration is, and
    // long enough for the spinner to draw an arc rather than the single dot
    // its first frame is
    await tester.pump(const Duration(milliseconds: 900));
    // two more: the state the map reports lands in a post-frame callback, and
    // the frame that draws it has to be painted before the capture reads it
    await tester.pump();
    await tester.pump();
  }

  /// The app bar title at the width of the emulator the map check uses, which
  /// is narrower than a modern phone: the redesign is not done if the title
  /// only stops clipping on the screen it was measured on.
  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('the title at 320 px, ${locale.languageCode}', (tester) async {
      await pumpPicker(
        tester,
        locale,
        tilesUrl: '',
        size: const Size(640, 1280),
        ratio: 2,
      );
      await expectLater(
        find.byType(PinPickerScreen),
        matchesGoldenFile(
          'goldens/pin_picker_narrow_${locale.languageCode}.png',
        ),
      );
    });
  }

  for (final locale in const [Locale('en'), Locale('ar')]) {
    final lang = locale.languageCode;

    testWidgets('the wait before the map, $lang', (tester) async {
      await pumpPicker(tester, locale, tilesUrl: _tiles, open: _never);
      expect(find.byType(AppLoadingState), findsOneWidget);
      // no pin over a map that is not drawn yet
      expect(find.byIcon(Icons.location_on), findsNothing);
      // use my location and confirm, and no way out: a wait is not a dead end
      expect(find.byType(AppButton), findsNWidgets(2));
      await expectLater(
        find.byType(PinPickerScreen),
        matchesGoldenFile('goldens/pin_picker_loading_$lang.png'),
      );
    });

    testWidgets('no map file in this build, $lang', (tester) async {
      await pumpPicker(tester, locale, tilesUrl: '');
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.byIcon(Icons.location_on), findsNothing);
      // use my location, confirm, and the way out to the address form
      expect(find.byType(AppButton), findsNWidgets(3));
      await expectLater(
        find.byType(PinPickerScreen),
        matchesGoldenFile('goldens/pin_picker_empty_$lang.png'),
      );
    });

    testWidgets('a point outside the map, $lang', (tester) async {
      await pumpPicker(
        tester,
        locale,
        tilesUrl: _tiles,
        open: _covered,
        initial: _outsidePoint,
      );
      // the quiet state, not the error one: the map is fine, this place is
      // simply past the end of it, so there is no retry to offer
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.byType(AppErrorState), findsNothing);
      expect(find.byIcon(Icons.location_on), findsNothing);
      // use my location, confirm, and the way out to the address form
      expect(find.byType(AppButton), findsNWidgets(3));
      await expectLater(
        find.byType(PinPickerScreen),
        matchesGoldenFile('goldens/pin_picker_outside_$lang.png'),
      );
    });

    testWidgets('no point to open on at all, $lang', (tester) async {
      // the fifth state, and the one nobody had a frame of: the address has no
      // point and the phone has not said where it is, so the map has nothing to
      // open on. The title here is the only thing the screen says.
      await pumpPicker(
        tester,
        locale,
        tilesUrl: _tiles,
        open: _covered,
        initial: null,
      );
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.byType(AppErrorState), findsNothing);
      expect(find.byIcon(Icons.location_on), findsNothing);
      // use my location, confirm, and the way out to the address form
      expect(find.byType(AppButton), findsNWidgets(3));
      await expectLater(
        find.byType(PinPickerScreen),
        matchesGoldenFile('goldens/pin_picker_no_point_$lang.png'),
      );
    });

    testWidgets('a map that failed, $lang', (tester) async {
      await pumpPicker(tester, locale, tilesUrl: _tiles, open: _throws);
      expect(find.byType(AppErrorState), findsOneWidget);
      expect(find.byIcon(Icons.location_on), findsNothing);
      // retry, use my location, confirm, and the way out
      expect(find.byType(AppButton), findsNWidgets(4));
      await expectLater(
        find.byType(PinPickerScreen),
        matchesGoldenFile('goldens/pin_picker_error_$lang.png'),
      );
    });
  }
}
