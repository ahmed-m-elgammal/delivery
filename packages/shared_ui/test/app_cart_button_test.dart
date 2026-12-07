import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

Widget _host(
  int count, {
  VoidCallback? onTap,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: Center(
        child: AppCartButton(count: count, onTap: onTap),
      ),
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

  // The badge used to hang off the 48px hit area's corner: above and beside
  // the glyph in English, and out past the far edge in Arabic, where the
  // corner alignment mirrors. Every screen with a cart showed it, so this
  // keeps the label inside the button in both directions.
  testWidgets('the badge stays inside the button in both directions', (
    tester,
  ) async {
    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(_host(2, direction: direction));
      await tester.pumpAndSettle();
      final button = tester.getRect(find.byType(AppCartButton));
      final badge = tester.getRect(find.byType(Badge));
      final glyph = tester.getRect(find.byIcon(Icons.shopping_cart_rounded));
      expect(badge.left, greaterThanOrEqualTo(button.left));
      expect(badge.right, lessThanOrEqualTo(button.right));
      expect(badge.top, greaterThanOrEqualTo(button.top));
      expect(badge.bottom, lessThanOrEqualTo(button.bottom));
      // on the trailing side of the reading direction: right in English,
      // left in Arabic
      if (direction == TextDirection.ltr) {
        expect(badge.center.dx, greaterThan(glyph.center.dx));
      } else {
        expect(badge.center.dx, lessThan(glyph.center.dx));
      }
      // and on the glyph's top corner, not floating above it
      expect(badge.bottom, greaterThan(glyph.top));
    }
  });

  testWidgets('the widest label stays inside the button too', (tester) async {
    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(_host(120, direction: direction));
      await tester.pumpAndSettle();
      final button = tester.getRect(find.byType(AppCartButton));
      final badge = tester.getRect(find.byType(Badge));
      expect(badge.left, greaterThanOrEqualTo(button.left));
      expect(badge.right, lessThanOrEqualTo(button.right));
    }
  });

  testWidgets('a tap opens the cart', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(2, onTap: () => taps++));
    await tester.tap(find.byIcon(Icons.shopping_cart_rounded));
    expect(taps, 1);
  });
}
