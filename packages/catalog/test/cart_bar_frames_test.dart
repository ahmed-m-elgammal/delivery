import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/cart_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The cart bar at the counts where the plural form changes: 1, 2 and 11,
/// in both locales. Arabic has a different noun for each of the three, so a
/// fixed plural shows up here as a wrong word instead of a sentence in a
/// review. The label text is asserted as well as captured, so a copy
/// regression fails on the string and not only on a pixel diff.
void main() {
  setUpAll(loadBrandFonts);

  const labels = <String, String>{
    'en_1': '1 item · 95 EGP',
    'en_2': '2 items · 95 EGP',
    'en_11': '11 items · 95 EGP',
    'ar_1': 'منتج واحد · 95 ج.م',
    'ar_2': '2 منتجين · 95 ج.م',
    'ar_11': '11 منتج · 95 ج.م',
  };

  Future<void> frame(WidgetTester tester, Locale locale, int count) async {
    tester.view.physicalSize = const Size(1170, 420);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: Scaffold(
          backgroundColor: const Color(0xFFFFFFFF),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: CartBar(
              itemCount: count,
              totalPiasters: 9500,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final key = '${locale.languageCode}_$count';
    expect(find.text(labels[key]!), findsOneWidget);
    // The fixed plural that this replaced: "1 items" in English, and the MSA
    // dual on a two-item cart in Arabic.
    if (key == 'en_1') {
      expect(find.textContaining('items'), findsNothing);
    }
    if (key == 'ar_2') {
      expect(find.textContaining('منتجان'), findsNothing);
    }

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/cart_bar_$key.png'),
    );
  }

  for (final count in [1, 2, 11]) {
    testWidgets('cart bar English, $count', (t) async {
      await frame(t, const Locale('en'), count);
    });
    testWidgets('cart bar Arabic, $count', (t) async {
      await frame(t, const Locale('ar'), count);
    });
  }
}
