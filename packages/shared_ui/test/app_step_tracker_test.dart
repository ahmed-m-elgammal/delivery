import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

Widget _scene(Widget child, TextDirection direction) => MaterialApp(
  theme: brandTestTheme(),
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(width: 360, child: child),
      ),
    ),
  ),
);

void main() {
  setUpAll(loadBrandFonts);

  const steps = ['To restaurant', 'Picked up', 'Delivered'];

  testWidgets('a check for each step behind, a dot for the one in hand', (
    t,
  ) async {
    await t.pumpWidget(
      _scene(
        const AppStepTracker(steps: steps, done: 2, active: 1),
        TextDirection.ltr,
      ),
    );
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    expect(find.text('Picked up'), findsOneWidget);
  });

  testWidgets('nothing behind the first step', (t) async {
    await t.pumpWidget(
      _scene(
        const AppStepTracker(steps: steps, done: 0, active: 0),
        TextDirection.ltr,
      ),
    );
    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });

  testWidgets('goldens', (t) async {
    for (final lang in {
      'en': TextDirection.ltr,
      'ar': TextDirection.rtl,
    }.entries) {
      final ar = lang.key == 'ar';
      await t.pumpWidget(
        _scene(
          AppStepTracker(
            steps: ar ? ['للمطعم', 'استلمت', 'سلّمت'] : steps,
            done: 2,
            active: 1,
          ),
          lang.value,
        ),
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/app_step_tracker_${lang.key}.png'),
      );
    }
  });
}
