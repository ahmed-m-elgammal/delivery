import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('shows the words with an icon, not colour alone', (t) async {
    await t.pumpWidget(
      _wrap(const AppStaleBanner(message: "Can't refresh. Times may be old.")),
    );
    expect(find.text("Can't refresh. Times may be old."), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
  });

  testWidgets('the words carry the error colour', (t) async {
    await t.pumpWidget(_wrap(const AppStaleBanner(message: 'Stale')));
    final text = t.widget<Text>(find.text('Stale'));
    expect(text.style?.color, AppColors.error);
  });
}
