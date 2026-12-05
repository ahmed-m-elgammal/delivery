import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The three state accents side by side in both languages: empty, error
/// and offline. Motion is off so each capture is a still frame of the
/// Lottie accent, which is also what a reduced-motion user sees.
void main() {
  setUpAll(() async {
    await loadBrandFonts();
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  Future<void> shot(WidgetTester tester, Locale locale, String name) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final arabic = locale.languageCode == 'ar';
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        home: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: AppEmptyState(
                  title: arabic ? 'لسه مفيش طلبات' : 'No orders yet',
                ),
              ),
              Expanded(
                child: AppErrorState(
                  message: arabic
                      ? 'حصلت مشكلة في التحميل'
                      : 'Could not load. Please try again.',
                  retryLabel: arabic ? 'حاول تاني' : 'Try again',
                  onRetry: () {},
                ),
              ),
              Expanded(
                child: AppErrorState(
                  message: arabic
                      ? 'مفيش نت. اتأكد من الاتصال.'
                      : 'You are offline. Check your connection.',
                  art: AppStateArt.offline,
                  retryLabel: arabic ? 'حاول تاني' : 'Try again',
                  onRetry: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('state accents English', (tester) async {
    await shot(tester, const Locale('en'), 'states_accents_en');
  });

  testWidgets('state accents Arabic', (tester) async {
    await shot(tester, const Locale('ar'), 'states_accents_ar');
  });
}
