import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

// Shared fixtures for the order tracking screen tests, so the cancel row's own
// tests can live in a file named for them without either file copying this.

/// Repository serving a fixed detail, for screen behavior tests.
class ScreenRepository extends InMemoryOrdersRepository {
  ScreenRepository(this.detail);

  final OrderTrackingDetail? detail;
  int cancelCalls = 0;

  /// What the server answers when the screen asks to cancel: null cancels, a
  /// refusal is thrown the way the repository throws it.
  CancelRefusal? refuse;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;

  @override
  Future<void> cancelOrder() async {
    final refusal = refuse;
    if (refusal != null) throw CancelRefused(refusal);
    cancelCalls++;
  }
}

OrderPartTracking partOf(String name, List<String> codes) => OrderPartTracking(
  // an ordinary fixture is a known non-auto shop; null would mean the read
  // could not say, which leaves the cancel open and is not what these build
  autoConfirm: false,
  vendorNameEn: name,
  vendorNameAr: name,
  itemCount: 1,
  totalPiasters: 1000,
  flow: deliveryFlow,
  // the server's accepted_at column: an accepted part has one
  acceptedAt: codes.contains('accepted') ? DateTime(2025, 12, 3, 20, 1) : null,
  events: [
    for (var i = 0; i < codes.length; i++)
      OrderStepEvent(
        code: codes[i],
        at: DateTime.now().add(Duration(seconds: i)),
      ),
  ],
);

OrderTrackingDetail detailOf(List<OrderPartTracking> parts, {String? number}) =>
    OrderTrackingDetail(
      displayId: '1042',
      vendorCount: parts.length,
      itemCount: parts.length,
      totalPiasters: 3000,
      etaEn: 'About 25 min',
      etaAr: 'حوالي 25 دقيقة',
      parts: parts,
      cancelWindowMin: 5,
      helpWhatsappNumber: number,
    );

Future<void> pumpScreen(
  WidgetTester tester,
  OrdersRepository repository, {
  void Function(Uri)? onOpenLink,
  Size size = const Size(390, 1400),
  Locale locale = const Locale('en'),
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
      locale: locale,
      home: OrderTrackingScreen(repository: repository, onOpenLink: onOpenLink),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 500)),
  );
  await tester.pumpAndSettle();
}

/// The English copy, loaded from the ARB rather than spelled out in a test: a
/// literal breaks the next time the sentence is edited, and it cannot tell a
/// missing row from a changed word (0363).
Future<OrdersLocalizations> enLocalizations() =>
    OrdersLocalizations.delegate.load(const Locale('en'));
