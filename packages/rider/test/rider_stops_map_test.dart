import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// A map file this build does not have: the state every test that is not about
/// the map itself starts from, and the one the app is in when MAP_TILES_URL is
/// empty.
const _noMap = '';

/// What the release builds pass as MAP_TILES_URL.
const _tiles = 'https://tiles.example/arish.pmtiles';

const _pickupPin = {'lat': 31.1316, 'lon': 33.7984};
const _dropPin = {'lat': 31.0912, 'lon': 33.7712};

Widget _wrap(Widget child, {Locale locale = const Locale('en')}) => MaterialApp(
  locale: locale,
  theme: brandTestTheme(),
  localizationsDelegates: [
    ...RiderLocalizations.localizationsDelegates,
    ...LocationLocalizations.localizationsDelegates,
  ],
  supportedLocales: RiderLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

RiderOrder _order({
  Object? branchPin = _pickupPin,
  Object? customerPin = _dropPin,
}) => RiderOrder.fromJson(
  card(
    branchPin: branchPin as Map<String, dynamic>?,
    customerPin: customerPin as Map<String, dynamic>?,
  ),
);

Widget _map({
  Object? branchPin = _pickupPin,
  Object? customerPin = _dropPin,
  String tilesUrl = _tiles,
  Locale locale = const Locale('en'),
}) => _wrap(
  RiderStopsMap(
    order: _order(branchPin: branchPin, customerPin: customerPin),
    tilesUrl: tilesUrl,
    // the archive never opens: this file is about what the block hands the
    // map, and what it says when the map cannot draw. What a drawn map looks
    // like is packages/location's own test.
    openArchive: (url) async => throw StateError('no archive'),
  ),
  locale: locale,
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('a build with no map file draws no block at all', (tester) async {
    await tester.pumpWidget(_map(tilesUrl: _noMap));

    // not even a heading: the screen a rider already knows is the whole
    // screen, and the Directions buttons do the work
    expect(find.byType(RiderStopsMap), findsOneWidget);
    expect(find.text('On the map'), findsNothing);
    expect(find.byType(PinsMap), findsNothing);
  });

  testWidgets('a shop with no pin says which end cannot be shown', (
    tester,
  ) async {
    await tester.pumpWidget(_map(branchPin: null));

    expect(find.text('On the map'), findsOneWidget);
    expect(
      find.text(
        "The shop has no map point, so the map can't show both ends. "
        'Its address below still opens in your maps app.',
      ),
      findsOneWidget,
    );
    expect(find.byType(PinsMap), findsNothing, reason: 'one end is no map');
  });

  testWidgets('a customer with no pin says which end cannot be shown', (
    tester,
  ) async {
    await tester.pumpWidget(_map(customerPin: null));

    expect(
      find.text(
        "The customer has no map point, so the map can't show both ends. "
        'The address below still opens in your maps app.',
      ),
      findsOneWidget,
    );
    expect(find.byType(PinsMap), findsNothing);
  });

  testWidgets('neither stop with a pin says so once', (tester) async {
    await tester.pumpWidget(_map(branchPin: null, customerPin: null));

    expect(
      find.text(
        'Neither stop has a map point, so there is nothing to put on a map. '
        'The addresses below still open in your maps app.',
      ),
      findsOneWidget,
    );
    expect(find.byType(PinsMap), findsNothing);
  });

  testWidgets('both pins go to the map, one labelled each', (tester) async {
    await tester.pumpWidget(_map());
    await _settle(tester);

    final map = tester.widget<PinsMap>(find.byType(PinsMap));
    expect(map.pins.map((pin) => pin.id), ['pickup', 'drop']);
    expect(map.pins[0].latitude, _pickupPin['lat']);
    expect(map.pins[0].longitude, _pickupPin['lon']);
    expect(map.pins[1].latitude, _dropPin['lat']);
    expect(map.pins[1].longitude, _dropPin['lon']);
    expect((map.pins[0].child! as RiderMapPin).label, 'Pickup');
    expect((map.pins[1].child! as RiderMapPin).label, 'Drop-off');
    // one word above its dot and one below, so two ends a street apart do not
    // stack their labels
    expect((map.pins[0].child! as RiderMapPin).labelAbove, isTrue);
    expect((map.pins[1].child! as RiderMapPin).labelAbove, isFalse);
    // the same file the customer side draws
    expect(map.tilesUrl, _tiles);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the map speaks the rider module\'s own words when it fails', (
    tester,
  ) async {
    await tester.pumpWidget(_map());
    await _settle(tester);

    // the map's failure is the customer side's mechanism; the words are the
    // rider's, because a rider is not a customer and this screen is his
    expect(find.text("The map didn't load."), findsOneWidget);
    expect(find.text("That's usually a connection problem."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the order screen carries the block between cash and stops', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(card()),
          actions: FakeActions([card()]),
          onCall: (_) {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(RiderStopsMap), findsOneWidget);
  });
}
