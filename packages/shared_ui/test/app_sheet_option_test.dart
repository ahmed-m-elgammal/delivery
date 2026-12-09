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

  testWidgets('a row with an action takes it; a null one is inert', (t) async {
    var taps = 0;
    await t.pumpWidget(
      _scene(
        Column(
          children: [
            AppSheetOption(
              icon: Icons.undo_rounded,
              label: "Can't take it",
              onTap: () => taps++,
            ),
            const AppSheetOption(
              icon: Icons.call_rounded,
              label: 'Call support',
            ),
          ],
        ),
        TextDirection.ltr,
      ),
    );
    await t.tap(find.text("Can't take it"));
    await t.tap(find.text('Call support'));
    expect(taps, 1);
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
  });

  testWidgets('goldens', (t) async {
    for (final lang in {
      'en': TextDirection.ltr,
      'ar': TextDirection.rtl,
    }.entries) {
      final ar = lang.key == 'ar';
      await t.pumpWidget(
        _scene(
          Column(
            children: [
              AppSheetOption(
                icon: Icons.undo_rounded,
                label: ar ? 'مش هقدر آخده' : "Can't take it",
                onTap: () {},
              ),
              AppSheetOption(
                icon: Icons.headset_mic_rounded,
                label: ar ? 'كلّم الدعم' : 'Call support',
                onTap: () {},
              ),
            ],
          ),
          lang.value,
        ),
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/app_sheet_option_${lang.key}.png'),
      );
    }
  });
}
