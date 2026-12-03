import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

Widget _wrap(Widget child, {TextDirection direction = TextDirection.ltr}) {
  return MaterialApp(
    home: Directionality(
      textDirection: direction,
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('AppCard taps and renders child', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        AppCard(
          onTap: () => taps++,
          child: const AppStatusPill(label: 'New'),
        ),
      ),
    );
    expect(find.text('New'), findsOneWidget);
    await tester.tap(find.byType(AppCard));
    expect(taps, 1);
  });

  testWidgets('AppChip reports selection', (tester) async {
    bool? value;
    await tester.pumpWidget(
      _wrap(
        AppChip(label: 'Vegan', selected: true, onSelected: (v) => value = v),
      ),
    );
    final chip = tester.widget<ChoiceChip>(find.byType(ChoiceChip));
    expect(chip.selected, isTrue);
    await tester.tap(find.byType(AppChip));
    expect(value, isFalse);
  });

  testWidgets('AppBadge shows a count and a dot', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const Column(
          children: [
            AppBadge(count: 3, child: Icon(Icons.shopping_cart_outlined)),
            AppBadge(child: Icon(Icons.notifications_outlined)),
          ],
        ),
      ),
    );
    expect(find.text('3'), findsOneWidget);
    expect(find.byType(Badge), findsNWidgets(2));
  });

  testWidgets('AppStatusPill renders every tone', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const Column(
          children: [
            AppStatusPill(label: 'Pending'),
            AppStatusPill(label: 'Accepted', tone: AppStatusTone.success),
            AppStatusPill(label: 'Late', tone: AppStatusTone.warning),
            AppStatusPill(label: 'Cancelled', tone: AppStatusTone.danger),
          ],
        ),
      ),
    );
    for (final label in ['Pending', 'Accepted', 'Late', 'Cancelled']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('AppStatusPill renders Arabic in RTL', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const AppStatusPill(label: 'مقبول', tone: AppStatusTone.success),
        direction: TextDirection.rtl,
      ),
    );
    expect(find.text('مقبول'), findsOneWidget);
  });
}
