import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

Widget _wrap(Widget child, {TextDirection direction = TextDirection.ltr}) {
  return MaterialApp(
    home: Directionality(
      textDirection: direction,
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('shows the label and handles taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(AppButton(label: 'Save', onPressed: () => taps++)),
    );
    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.byType(AppButton));
    expect(taps, 1);
  });

  testWidgets('loading state disables the button', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(AppButton(label: 'Save', onPressed: () => taps++, loading: true)),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(AppButton));
    expect(taps, 0);
  });

  testWidgets('renders in RTL layout', (tester) async {
    await tester.pumpWidget(
      _wrap(
        AppButton(label: 'حفظ', onPressed: () {}),
        direction: TextDirection.rtl,
      ),
    );
    expect(find.text('حفظ'), findsOneWidget);
  });
}
