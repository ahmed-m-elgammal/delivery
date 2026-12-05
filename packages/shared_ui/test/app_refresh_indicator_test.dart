import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

Widget _host(Future<void> Function() onRefresh) => MaterialApp(
  home: Scaffold(
    body: AppRefreshIndicator(
      onRefresh: onRefresh,
      // two rows: shorter than the screen, so the pull only works
      // because the child always scrolls
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 48, child: Text('one')),
          SizedBox(height: 48, child: Text('two')),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('pulling down runs the refresh and spins until it ends', (
    tester,
  ) async {
    var calls = 0;
    final done = Completer<void>();
    await tester.pumpWidget(
      _host(() {
        calls++;
        return done.future;
      }),
    );
    await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, 1);
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    done.complete();
    await tester.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('a short pull does not refresh', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      _host(() async {
        calls++;
      }),
    );
    await tester.drag(find.byType(ListView), const Offset(0, 10));
    await tester.pumpAndSettle();
    expect(calls, 0);
  });
}
