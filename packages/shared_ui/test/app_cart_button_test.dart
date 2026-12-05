import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

Widget _host(int count, {VoidCallback? onTap}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: AppCartButton(count: count, onTap: onTap),
    ),
  ),
);

void main() {
  testWidgets('an empty cart shows the bare icon, never a zero', (
    tester,
  ) async {
    await tester.pumpWidget(_host(0));
    expect(find.byIcon(Icons.shopping_cart_rounded), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('the count shows on the badge and changes in place', (
    tester,
  ) async {
    await tester.pumpWidget(_host(3));
    expect(find.text('3'), findsOneWidget);
    await tester.pumpWidget(_host(4));
    await tester.pumpAndSettle();
    expect(find.text('4'), findsOneWidget);
    expect(find.text('3'), findsNothing);
  });

  testWidgets('the badge comes back when the cart fills again', (tester) async {
    await tester.pumpWidget(_host(2));
    expect(find.text('2'), findsOneWidget);
    await tester.pumpWidget(_host(0));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsNothing);
    await tester.pumpWidget(_host(5));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('a big cart reads 99+', (tester) async {
    await tester.pumpWidget(_host(120));
    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('a tap opens the cart', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(2, onTap: () => taps++));
    await tester.tap(find.byIcon(Icons.shopping_cart_rounded));
    expect(taps, 1);
  });
}
