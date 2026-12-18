import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

Widget _wrap(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  testWidgets('AppEmptyState shows all parts and fires action', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        AppEmptyState(
          title: 'No orders yet',
          message: 'Browse the market to start',
          actionLabel: 'Browse',
          onAction: () => taps++,
        ),
      ),
    );
    expect(find.text('No orders yet'), findsOneWidget);
    expect(find.text('Browse the market to start'), findsOneWidget);
    await tester.tap(find.text('Browse'));
    expect(taps, 1);
  });

  testWidgets('AppErrorState retries', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      _wrap(
        AppErrorState(
          message: 'Network error',
          retryLabel: 'Try again',
          onRetry: () => retries++,
        ),
      ),
    );
    await tester.tap(find.text('Try again'));
    expect(retries, 1);
  });

  testWidgets('AppLoader shows optional caption', (tester) async {
    await tester.pumpWidget(_wrap(const AppLoader(label: 'Loading')));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading'), findsOneWidget);
  });

  testWidgets('AppImage shows error fallback on failure', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const AppImage(
          image: NetworkImage('https://invalid.example/x.png'),
          width: 64,
          height: 64,
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.broken_image_rounded), findsOneWidget);
  });

  testWidgets('PriceLabel joins amount and currency', (tester) async {
    await tester.pumpWidget(
      _wrap(const PriceLabel(amount: '45.00', currency: 'EGP')),
    );
    expect(find.text('45.00 EGP'), findsOneWidget);
  });

  testWidgets('QuantityStepper respects bounds', (tester) async {
    var value = 2;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _wrap(
          QuantityStepper(
            value: value,
            valueLabel: '$value',
            decreaseLabel: 'Remove one',
            increaseLabel: 'Add another',
            min: 1,
            max: 3,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      ),
    );
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    expect(value, 3);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add_rounded))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.pump();
    expect(value, 1);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.remove_rounded))
          .onPressed,
      isNull,
    );
  });
}
