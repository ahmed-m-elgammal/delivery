import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The address line has to look the same in both languages: same order, and
/// on the app's own side of the card.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> frame(
    WidgetTester tester,
    TextDirection direction,
    String name,
    List<Widget> children,
  ) async {
    await tester.pumpWidget(brandScene(children, direction: direction));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/bidi_$name.png'),
    );
  }

  // The same three lines in both scenes: the order inside each line must not
  // change with the app's direction.
  // Full width on purpose: a short line hugs its text, so only a wide box
  // shows which side of the card the line sits on.
  const lines = [
    SizedBox(width: 768, child: AppBidiText('9 Road 233')),
    SizedBox(width: 768, child: AppBidiText('12 Street 9, Maadi')),
    SizedBox(width: 768, child: AppBidiText('شارع ٩، المعادي')),
  ];

  testWidgets('address lines English', (tester) async {
    await frame(tester, TextDirection.ltr, 'address_en', lines);
  });

  testWidgets('address lines Arabic', (tester) async {
    await frame(tester, TextDirection.rtl, 'address_ar', lines);
  });
}
