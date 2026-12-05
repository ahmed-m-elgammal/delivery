import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The same banner in both languages: icon first, words wrapping beside it.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> frame(
    WidgetTester tester,
    TextDirection direction,
    String name,
    String message,
  ) async {
    await tester.pumpWidget(
      brandScene([
        SizedBox(width: 768, child: AppStaleBanner(message: message)),
      ], direction: direction),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/stale_banner_$name.png'),
    );
  }

  testWidgets('stale banner English', (tester) async {
    await frame(
      tester,
      TextDirection.ltr,
      'en',
      "Can't refresh. The times shown may be out of date.",
    );
  });

  testWidgets('stale banner Arabic', (tester) async {
    await frame(
      tester,
      TextDirection.rtl,
      'ar',
      'مش قادرين نحدّث. الأوقات اللي فوق يمكن تكون قديمة.',
    );
  });
}
