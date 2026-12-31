import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/src/presentation/widgets/meta_line.dart';

/// The order card's meta line on its own.
///
/// The widget's whole guarantee is a layout decision - draw the line whole
/// while it fits, otherwise draw the segments with no separator - and until
/// now nothing tested that decision itself. The width guard next door only
/// caught a regression through the card, and it cannot see the stacked case at
/// all, because a stacked line carries no separator to find. These are the
/// three shapes: fits, does not fit, and a parent that gives no width to
/// measure against.
void main() {
  const line = '1 shop · 3 items · cash on delivery';

  Future<void> pumpLine(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: Center(child: child))),
    );
  }

  List<String> drawnSegments(WidgetTester tester) => tester
      .widgetList<Text>(
        find.descendant(of: find.byType(MetaLine), matching: find.byType(Text)),
      )
      .map((text) => text.data ?? '')
      .toList();

  testWidgets('a line that fits is drawn whole, separator and all', (
    tester,
  ) async {
    await pumpLine(tester, const SizedBox(width: 800, child: MetaLine(text: line)));

    expect(find.text(line), findsOneWidget);
    expect(
      find.descendant(of: find.byType(MetaLine), matching: find.byType(Column)),
      findsNothing,
      reason: 'a line that fits must stay one paragraph',
    );
  });

  testWidgets('a line that does not fit is drawn as segments, no separator', (
    tester,
  ) async {
    await pumpLine(tester, const SizedBox(width: 60, child: MetaLine(text: line)));

    expect(drawnSegments(tester), ['1 shop', '3 items', 'cash on delivery']);
    expect(drawnSegments(tester).where((s) => s.contains('·')), isEmpty);
  });

  testWidgets('an unbounded parent stacks instead of trusting "it fits"', (
    tester,
  ) async {
    await pumpLine(
      tester,
      const SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: MetaLine(text: line),
      ),
    );

    expect(
      drawnSegments(tester),
      hasLength(3),
      reason: 'with no width to measure, the plain line puts a dot at an edge',
    );
    expect(drawnSegments(tester).where((s) => s.contains('·')), isEmpty);
  });

  testWidgets('a line with no separator in it is left alone', (tester) async {
    await pumpLine(tester, const SizedBox(width: 60, child: MetaLine(text: 'cash on delivery')));

    expect(drawnSegments(tester), ['cash on delivery']);
  });

  testWidgets('a language that joins its segments another way can say so', (
    tester,
  ) async {
    await pumpLine(
      tester,
      SizedBox(
        width: 60,
        child: MetaLine(text: '1 shop | 3 items', separator: _pipe),
      ),
    );

    expect(drawnSegments(tester), ['1 shop', '3 items']);
  });

  testWidgets('the stacked line is one semantics node, not three', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpLine(tester, const SizedBox(width: 60, child: MetaLine(text: line)));

    expect(find.bySemanticsLabel('1 shop 3 items cash on delivery'), findsOneWidget);
    handle.dispose();
  });
}

final RegExp _pipe = RegExp(r'\s*\|\s*');
