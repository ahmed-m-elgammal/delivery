import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The home row's four tiles at row size and at 168 px, in both languages,
/// so the artwork can be reviewed as one set before it ships.
void main() {
  setUpAll(loadBrandFonts);

  const tiles = [
    ('restaurants', 'Restaurants', 'مطاعم'),
    ('market', 'Market', 'ماركت'),
    ('supermarket', 'Supermarket', 'سوبر ماركت'),
    ('store', 'Store', 'محل'),
  ];

  Widget tile(String asset, String label, double size, TextStyle? style) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/categories/$asset.png',
          package: 'shared_ui',
          width: size,
          height: size,
          fit: BoxFit.contain,
        ),
        SizedBox(height: AppSpacing.xs),
        Text(label, textAlign: TextAlign.center, style: style),
      ],
    );
  }

  Future<void> shot(
    WidgetTester tester, {
    required bool arabic,
    required String name,
  }) async {
    tester.view.physicalSize = const Size(2400, 1060);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: brandTestTheme(),
          home: Directionality(
            textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
            child: ColoredBox(
              color: AppColors.background,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Builder(
                  builder: (context) {
                    final theme = Theme.of(context).textTheme;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final t in tiles)
                              tile(
                                t.$1,
                                arabic ? t.$3 : t.$2,
                                AppSize.categoryPhoto,
                                theme.labelSmall?.copyWith(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: AppSpacing.lg),
                        Row(
                          children: [
                            for (final t in tiles)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: AppSpacing.md,
                                ),
                                child: tile(
                                  t.$1,
                                  arabic ? t.$3 : t.$2,
                                  168,
                                  theme.titleSmall?.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      for (final t in tiles) {
        await precacheImage(
          AssetImage('assets/categories/${t.$1}.png', package: 'shared_ui'),
          tester.element(find.byType(Navigator)),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump();
    await expectLater(
      find.byType(Directionality).first,
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('tiles review en', (t) => shot(t, arabic: false, name: 'tiles_row_en'));
  testWidgets('tiles review ar', (t) => shot(t, arabic: true, name: 'tiles_row_ar'));
}
