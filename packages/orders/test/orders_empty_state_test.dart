import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:shared_ui/shared_ui.dart';

class _PendingOrders extends InMemoryOrdersRepository {
  var response = Completer<OrdersData>();

  @override
  Future<OrdersData> fetchOrders() => response.future;
}

void main() {
  testWidgets('loading, failed read, retry and genuine empty are distinct', (
    tester,
  ) async {
    final repository = _PendingOrders();
    var browsed = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: OrdersLocalizations.localizationsDelegates,
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: Scaffold(
          body: OrdersBody(
            repository: repository,
            onBrowse: () => browsed = true,
          ),
        ),
      ),
    );
    await tester.pump(AppMotion.skeletonDelay);
    expect(find.byType(AppSkeletonGate), findsOneWidget);
    expect(find.byType(AppEmptyState), findsNothing);
    repository.response.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.byType(AppEmptyState), findsNothing);
    repository.response = Completer<OrdersData>();
    final error = tester.widget<AppErrorState>(find.byType(AppErrorState));
    await tester.tap(find.text(error.retryLabel!));
    await tester.pump();
    expect(find.byType(AppSkeletonGate), findsOneWidget);
    expect(find.byType(AppEmptyState), findsNothing);
    repository.response.complete(
      const OrdersData(activeOrder: null, pastOrders: []),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppErrorState), findsNothing);
    expect(find.text('No orders yet'), findsOneWidget);
    await tester.tap(find.text('Make your first order'));
    expect(browsed, isTrue);
  });
}
