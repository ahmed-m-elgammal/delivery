import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/src/presentation/widgets/timeline_connector.dart';
import 'package:orders/orders_testing.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// A repository that also pushes live changes, so the test can move the
/// order to delivered the way Realtime does.
class _LiveTrackingRepository extends InMemoryOrdersRepository
    implements LiveOrderSource {
  OrderTrackingDetail? detail;
  void Function()? onChange;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;

  @override
  Future<OrderLiveSubscription?> watchActiveOrder(
    void Function() onChange,
  ) async {
    this.onChange = onChange;
    return _LiveSubscription();
  }

  void push() => onChange?.call();
}

class _LiveSubscription implements OrderLiveSubscription {
  @override
  Future<void> cancel() async {}
}

/// The delivered beat on the tracking screen: the success art plays once
/// and rests, and the headline cross-fades on the status token instead of
/// snapping (Wave 2, Ali 61461971).
void main() {
  setUpAll(loadBrandFonts);

  Future<_LiveTrackingRepository> pumpScreen(
    WidgetTester tester,
    OrderTrackingDetail detail,
  ) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final repo = _LiveTrackingRepository()..detail = detail;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: OrderTrackingScreen(repository: repo),
      ),
    );
    await tester.pump();
    await tester.pump();
    return repo;
  }

  /// The headline only, so the timeline's step labels do not match.
  Finder headlineOf() => find.descendant(
    of: find.byType(AnimatedSwitcher).first,
    matching: find.byType(Text),
  );

  Finder headline(String text) => find.descendant(
    of: find.byType(AnimatedSwitcher).first,
    matching: find.text(text),
  );

  Finder successArt() => find.byWidgetPredicate(
    (w) => w is AppStateArtView && w.art == AppStateArt.success,
  );

  testWidgets('the headline cross-fades on the token duration', (tester) async {
    final repo = await pumpScreen(tester, wireframeTracking());
    final before = tester.widgetList<Text>(headlineOf()).single.data;
    expect(before, isNot('Delivered'));

    final switcher = tester.widget<AnimatedSwitcher>(
      find.byType(AnimatedSwitcher).first,
    );
    expect(switcher.duration, AppMotion.statusCrossFade);

    repo.detail = deliveredTracking();
    repo.push();
    await tester.pump();
    await tester.pump();
    await tester.pump(AppMotion.statusCrossFade ~/ 2);

    // mid-fade: the old headline is still on its way out
    expect(headline(before!), findsOneWidget);
    expect(headline('Delivered'), findsOneWidget);

    await tester.pump(AppMotion.statusCrossFade);
    expect(headline(before), findsNothing);
    expect(headline('Delivered'), findsOneWidget);
  });

  testWidgets('the delivered art plays once and rests', (tester) async {
    await pumpScreen(tester, deliveredTracking());
    expect(successArt(), findsOneWidget);
    // long enough for the one-shot accent to finish
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('holds a still frame with motion off', (tester) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    await pumpScreen(tester, deliveredTracking());
    expect(successArt(), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('no delivered art while the order is still moving', (
    tester,
  ) async {
    await pumpScreen(tester, wireframeTracking());
    expect(successArt(), findsNothing);
  });

  testWidgets('the connector lays out while the timeline measures rows', (
    tester,
  ) async {
    // motion on: the growing fill must not ask for an infinite height
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        home: const Scaffold(
          body: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    Text('dot'),
                    Expanded(child: TimelineConnector(filled: true)),
                  ],
                ),
                Text('step'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pump(AppMotion.page);
    expect(tester.takeException(), isNull);
  });
}
