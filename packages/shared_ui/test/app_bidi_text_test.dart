import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

Widget _wrap(String text, {required TextDirection direction}) => MaterialApp(
  home: Directionality(
    textDirection: direction,
    child: Scaffold(body: AppBidiText(text)),
  ),
);

Text _text(WidgetTester tester) => tester.widget<Text>(
  find.descendant(
    of: find.byType(AppBidiText),
    matching: find.byType(Text),
  ),
);

void main() {
  test('the first strong letter decides, not the digits', () {
    expect(textDirectionFor('9 Road 233'), TextDirection.ltr);
    expect(textDirectionFor('12 Street 9'), TextDirection.ltr);
    expect(textDirectionFor('+201000000002'), TextDirection.ltr);
    expect(textDirectionFor('12 / 9'), TextDirection.ltr);
    expect(textDirectionFor(''), TextDirection.ltr);
    expect(textDirectionFor('٩ شارع ٢٣٣'), TextDirection.rtl);
    expect(textDirectionFor('شارع 9'), TextDirection.rtl);
    expect(textDirectionFor('المعادي'), TextDirection.rtl);
  });

  testWidgets('a Latin address keeps its order and its side in Arabic', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap('9 Road 233', direction: TextDirection.rtl));
    final text = _text(tester);
    expect(text.textDirection, TextDirection.ltr);
    expect(text.textAlign, TextAlign.right);
    expect(find.text('9 Road 233'), findsOneWidget);
  });

  testWidgets('an Arabic address reads right to left in Arabic', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap('٩ شارع ٢٣٣', direction: TextDirection.rtl));
    final text = _text(tester);
    expect(text.textDirection, TextDirection.rtl);
    expect(text.textAlign, TextAlign.right);
  });

  testWidgets('a Latin line sits on the left in English', (tester) async {
    await tester.pumpWidget(_wrap('9 Road 233', direction: TextDirection.ltr));
    final text = _text(tester);
    expect(text.textDirection, TextDirection.ltr);
    expect(text.textAlign, TextAlign.left);
  });

  testWidgets('an Arabic line in English keeps its own order', (tester) async {
    await tester.pumpWidget(_wrap('شارع ٩', direction: TextDirection.ltr));
    final text = _text(tester);
    expect(text.textDirection, TextDirection.rtl);
    expect(text.textAlign, TextAlign.left);
  });
}
