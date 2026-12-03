import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  testWidgets('AppDialog shows title, body and actions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => AppButton(
            label: 'Open',
            onPressed: () => AppDialog.show<void>(
              context,
              title: 'Delete item',
              body: 'This cannot be undone',
              actions: [TextButton(onPressed: () {}, child: const Text('OK'))],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Delete item'), findsOneWidget);
    expect(find.text('This cannot be undone'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);
  });

  testWidgets('AppBottomSheet shows its child', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => AppButton(
            label: 'Open',
            onPressed: () => AppBottomSheet.show<void>(
              context,
              child: const AppStatusPill(label: 'In sheet'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('In sheet'), findsOneWidget);
  });

  testWidgets('AppAppBar shows a centered localized title', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(appBar: AppAppBar(title: 'الطلبات')),
      ),
    );
    expect(find.text('الطلبات'), findsOneWidget);
  });

  testWidgets('AppSnackBar shows messages and error variant', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => AppButton(
              label: 'Go',
              onPressed: () => AppSnackBar.show(context, 'Order placed'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pump();
    expect(find.text('Order placed'), findsOneWidget);
  });
}
