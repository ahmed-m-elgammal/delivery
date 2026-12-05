import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// Repository serving a fixed detail, for screen behavior tests.
class _FixedRepository extends InMemoryOrdersRepository {
  _FixedRepository(this.detail);

  final OrderTrackingDetail? detail;
  int cancelCalls = 0;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;

  @override
  Future<void> cancelOrder() async => cancelCalls++;
}

OrderPartTracking _part(String name, List<String> codes) => OrderPartTracking(
  vendorNameEn: name,
  vendorNameAr: name,
  itemCount: 1,
  totalPiasters: 1000,
  flow: deliveryFlow,
  events: [
    for (var i = 0; i < codes.length; i++)
      OrderStepEvent(
        code: codes[i],
        at: DateTime.now().add(Duration(seconds: i)),
      ),
  ],
);

OrderTrackingDetail _detail(List<OrderPartTracking> parts, {String? number}) =>
    OrderTrackingDetail(
      displayId: '1042',
      vendorCount: parts.length,
      itemCount: parts.length,
      totalPiasters: 3000,
      etaEn: 'about 25 min',
      etaAr: 'حوالي 25 دقيقة',
      parts: parts,
      cancelWindowMin: 5,
      helpWhatsappNumber: number,
    );

Future<void> _pump(
  WidgetTester tester,
  OrdersRepository repository, {
  void Function(Uri)? onOpenLink,
  Size size = const Size(390, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        ...OrdersLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: OrdersLocalizations.supportedLocales,
      home: OrderTrackingScreen(repository: repository, onOpenLink: onOpenLink),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 500)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  testWidgets('three vendors fit without overflow at phone width', (t) async {
    final repo = _FixedRepository(
      _detail([
        _part('Abu Tarek Restaurant', ['placed']),
        _part('Zaghloul Market', ['placed']),
        _part('Al Salam Pharmacy', ['placed']),
      ]),
    );
    await _pump(t, repo, size: const Size(320, 1400));
    expect(t.takeException(), isNull);
    expect(find.text('Al Salam Pharmacy'), findsWidgets);
  });

  testWidgets('item and vendor counts use plural forms', (t) async {
    final repo = _FixedRepository(
      _detail([
        _part('Zaghloul Market', ['placed']),
      ]),
    );
    await _pump(t, repo);
    expect(find.textContaining('1 vendor ·'), findsOneWidget);
    expect(find.textContaining('1 item'), findsWidgets);
    expect(find.textContaining('1 items'), findsNothing);
  });

  testWidgets('Help stays disabled until a number exists', (t) async {
    final repo = _FixedRepository(
      _detail([
        _part('V', ['placed']),
      ]),
    );
    await _pump(t, repo, onOpenLink: (_) {});
    final help = t.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Help'),
    );
    expect(help.onPressed, isNull);
  });

  testWidgets('Help opens WhatsApp with the order number', (t) async {
    Uri? opened;
    final repo = _FixedRepository(
      _detail([
        _part('V', ['placed']),
      ], number: '+201000000000'),
    );
    await _pump(t, repo, onOpenLink: (uri) => opened = uri);

    await t.tap(find.widgetWithText(OutlinedButton, 'Help'));

    expect(opened!.host, 'wa.me');
    expect(opened!.path, '/201000000000');
    expect(opened!.queryParameters['text'], contains('1042'));
  });

  testWidgets('Cancel asks first, then cancels the whole order', (t) async {
    final repo = _FixedRepository(
      _detail([
        _part('V', ['placed']),
      ]),
    );
    await _pump(t, repo);

    await t.tap(find.text('Cancel order'));
    await t.pumpAndSettle();
    expect(find.text('Cancel this order?'), findsOneWidget);
    expect(repo.cancelCalls, 0);

    await t.tap(find.widgetWithText(TextButton, 'Cancel order'));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pumpAndSettle();
    expect(repo.cancelCalls, 1);
  });

  testWidgets('Cancel is a plain line once the vendor accepted', (t) async {
    final repo = _FixedRepository(
      _detail([
        _part('V', ['placed', 'accepted']),
      ]),
    );
    await _pump(t, repo);

    expect(
      find.ancestor(
        of: find.text('Cancel order'),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
    expect(find.textContaining('Not available'), findsOneWidget);
  });

  testWidgets('a cancelled order ends its timeline on Cancelled', (t) async {
    final repo = _FixedRepository(
      _detail([
        _part('V', ['placed', 'cancelled']),
      ]),
    );
    await _pump(t, repo);

    expect(find.text('Cancelled'), findsWidgets);
    expect(find.text('Delivered'), findsNothing);
  });

  testWidgets('the estimate shows while moving, hides when all stopped', (
    t,
  ) async {
    await _pump(
      t,
      _FixedRepository(
        _detail([
          _part('V', ['placed']),
        ]),
      ),
    );
    expect(find.text('Estimated time'), findsOneWidget);
  });

  testWidgets('every part cancelled or rejected hides the estimate', (t) async {
    final repo = _FixedRepository(
      _detail([
        _part('A', ['placed', 'cancelled']),
        _part('B', ['placed', 'rejected']),
      ]),
    );
    await _pump(t, repo);
    expect(find.text('Estimated time'), findsNothing);
    expect(find.textContaining('about 25 min'), findsNothing);
  });

  testWidgets('one part still moving keeps the estimate', (t) async {
    final repo = _FixedRepository(
      _detail([
        _part('A', ['placed', 'rejected']),
        _part('B', ['placed']),
      ]),
    );
    await _pump(t, repo);
    expect(find.text('Estimated time'), findsOneWidget);
  });

  testWidgets('no live order shows the empty state with an action', (t) async {
    await _pump(t, _FixedRepository(null));
    expect(find.text('No live order'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('a finished order carries no cancel card', (t) async {
    const finished = [
      [
        'placed',
        'accepted',
        'preparing',
        'ready',
        'picked_up',
        'on_the_way',
        'delivered',
      ],
      ['placed', 'cancelled'],
      ['placed', 'rejected'],
    ];
    for (final codes in finished) {
      await _pump(t, _FixedRepository(_detail([_part('V', codes)])));
      expect(
        find.textContaining('Not available'),
        findsNothing,
        reason: 'on a ${codes.last} order',
      );
      expect(find.text('Cancel order'), findsNothing, reason: codes.last);
    }
  });

  testWidgets('an order still moving keeps the cancel line', (t) async {
    await _pump(
      t,
      _FixedRepository(
        _detail([
          _part('V', ['placed', 'accepted']),
        ]),
      ),
    );
    expect(find.textContaining('Not available'), findsOneWidget);
  });

  testWidgets('Help is not usable without a launcher, and opens it with one', (
    t,
  ) async {
    const number = '+201000000000';
    const help = 'Help';
    const whatsapp = 'Need help? WhatsApp us';

    // a configured number but no launcher: nothing to call, so neither
    // control may present itself as usable
    await _pump(
      t,
      _FixedRepository(
        _detail([
          _part('V', ['placed']),
        ], number: number),
      ),
    );
    expect(
      t
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, help))
          .onPressed,
      isNull,
    );
    expect(
      t
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, whatsapp))
          .onPressed,
      isNull,
    );

    // with the app's launcher both controls reach it with the order number
    final opened = <Uri>[];
    await _pump(
      t,
      _FixedRepository(
        _detail([
          _part('V', ['placed']),
        ], number: number),
      ),
      onOpenLink: opened.add,
    );
    await t.tap(find.widgetWithText(OutlinedButton, help));
    await t.tap(find.widgetWithText(OutlinedButton, whatsapp));

    expect(opened, hasLength(2));
    for (final link in opened) {
      expect(link.host, 'wa.me');
      expect(link.path, '/201000000000');
      expect(link.queryParameters['text'], contains('1042'));
    }
  });
}
