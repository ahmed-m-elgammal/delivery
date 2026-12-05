import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The one page route (tasks 5.21): a push still pushes, and the motion
/// switch keeps tests from waiting on a transition.
void main() {
  tearDown(AppMotion.turnOnForTests);

  /// A screen that says its name and can pop itself.
  Widget screen(String name) => Scaffold(
    body: Builder(
      builder: (context) => Column(
        children: [
          Text(name),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('back'),
          ),
        ],
      ),
    ),
  );

  testWidgets('a push shows the next screen and a pop comes back', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              AppPageRoute<void>(builder: (_) => screen('next')),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('next'), findsOneWidget);

    await tester.tap(find.text('back'));
    await tester.pumpAndSettle();
    expect(find.text('go'), findsOneWidget);
  });

  testWidgets('with motion off the next screen is there after one frame', (
    tester,
  ) async {
    AppMotion.turnOffForTests();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              AppPageRoute<void>(builder: (_) => screen('next')),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('go'));
    await tester.pump();
    expect(find.text('next'), findsOneWidget);
  });
}
