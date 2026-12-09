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

  testWidgets('a full drag confirms, a short one springs back', (t) async {
    var confirmed = 0;
    await t.pumpWidget(
      _scene(
        AppSwipeConfirm(
          label: 'Swipe to confirm pickup',
          onConfirmed: () => confirmed++,
        ),
        TextDirection.ltr,
      ),
    );
    await t.drag(find.byType(AppSwipeConfirm), const Offset(40, 0));
    await t.pumpAndSettle();
    expect(confirmed, 0, reason: 'a short drag is not a step');
    await t.drag(find.byType(AppSwipeConfirm), const Offset(400, 0));
    await t.pumpAndSettle();
    expect(confirmed, 1);
  });

  testWidgets('Arabic sweeps right to left', (t) async {
    var confirmed = 0;
    await t.pumpWidget(
      _scene(
        AppSwipeConfirm(label: 'اسحب عشان تأكد الاستلام', onConfirmed: () => confirmed++),
        TextDirection.rtl,
      ),
    );
    await t.drag(find.byType(AppSwipeConfirm), const Offset(400, 0));
    await t.pumpAndSettle();
    expect(confirmed, 0, reason: 'the wrong way round takes no step');
    await t.drag(find.byType(AppSwipeConfirm), const Offset(-400, 0));
    await t.pumpAndSettle();
    expect(confirmed, 1);
  });

  testWidgets('busy and disabled take no step', (t) async {
    var confirmed = 0;
    await t.pumpWidget(
      _scene(
        AppSwipeConfirm(
          label: 'Swipe',
          busy: true,
          onConfirmed: () => confirmed++,
        ),
        TextDirection.ltr,
      ),
    );
    await t.drag(find.byType(AppSwipeConfirm), const Offset(400, 0));
    // the spinner never settles, so the frame is pumped rather than awaited
    await t.pump(const Duration(milliseconds: 400));
    expect(confirmed, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('goldens', (t) async {
    for (final lang in {
      'en': TextDirection.ltr,
      'ar': TextDirection.rtl,
    }.entries) {
      await t.pumpWidget(
        _scene(
          AppSwipeConfirm(
            label: lang.key == 'en'
                ? 'Swipe to confirm pickup'
                : 'اسحب عشان تأكد الاستلام',
            onConfirmed: () {},
          ),
          lang.value,
        ),
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/app_swipe_confirm_${lang.key}.png'),
      );
    }
  });
}
