import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Tab switching (tasks 5.21): every tab keeps its state, only the one on
/// screen is visible, and the switch fades instead of cutting.
class _Counted extends StatefulWidget {
  const _Counted(this.label);

  final String label;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  /// How many times each tab was created, so a lost state shows up.
  static final Map<String, int> created = {};

  @override
  void initState() {
    super.initState();
    created.update(widget.label, (count) => count + 1, ifAbsent: () => 1);
  }

  @override
  Widget build(BuildContext context) => Center(child: Text(widget.label));
}

void main() {
  tearDown(AppMotion.turnOnForTests);

  testWidgets('shows the selected tab and keeps the other offstage', (
    tester,
  ) async {
    _CountedState.created.clear();
    await tester.pumpWidget(
      const MaterialApp(
        home: AppTabSwitcher(
          index: 0,
          children: [_Counted('one'), _Counted('two')],
        ),
      ),
    );

    expect(find.text('one'), findsOneWidget);
    expect(find.text('two'), findsNothing);
    expect(find.text('two', skipOffstage: false), findsOneWidget);
    expect(_CountedState.created, {'one': 1, 'two': 1});
  });

  testWidgets('a switch cross-fades and every tab stays alive', (
    tester,
  ) async {
    _CountedState.created.clear();
    var index = 0;
    late StateSetter setIndex;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            setIndex = setState;
            return AppTabSwitcher(
              index: index,
              children: const [_Counted('one'), _Counted('two')],
            );
          },
        ),
      ),
    );

    setIndex(() => index = 1);
    await tester.pump();
    final fades = tester
        .widgetList<FadeTransition>(
          find.descendant(
            of: find.byType(AppTabSwitcher),
            matching: find.byType(FadeTransition),
          ),
        )
        .toList();
    expect(fades.length, 2);
    expect(fades.any((fade) => fade.opacity.value < 1), isTrue);

    await tester.pumpAndSettle();
    expect(find.text('two'), findsOneWidget);
    expect(find.text('one'), findsNothing);
    expect(_CountedState.created, {'one': 1, 'two': 1});
  });

  testWidgets('with motion off the switch is instant', (tester) async {
    AppMotion.turnOffForTests();
    var index = 0;
    late StateSetter setIndex;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            setIndex = setState;
            return AppTabSwitcher(
              index: index,
              children: const [_Counted('one'), _Counted('two')],
            );
          },
        ),
      ),
    );

    setIndex(() => index = 1);
    await tester.pump();
    expect(find.text('two'), findsOneWidget);
    expect(find.text('one'), findsNothing);
  });
}
