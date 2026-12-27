import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The one switch (26 Dec 2026). It is a 48-point target, it says which state
/// it is in, and a switch with no visible label names itself to a screen
/// reader.
void main() {
  setUpAll(loadBrandFonts);

  Widget host(Widget child, {Locale locale = const Locale('en')}) =>
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        home: Scaffold(body: Center(child: child)),
      );

  testWidgets('the switch reports the value it is given', (tester) async {
    var changed = false;
    await tester.pumpWidget(
      host(AppSwitch(value: false, onChanged: (value) => changed = value)),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(changed, isTrue);
  });

  testWidgets('the target is at least 48 points', (tester) async {
    await tester.pumpWidget(host(AppSwitch(value: true, onChanged: (_) {})));
    await tester.pumpAndSettle();
    final size = tester.getSize(find.byType(AppSwitch));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets('a disabled switch does nothing', (tester) async {
    await tester.pumpWidget(host(const AppSwitch(value: true, onChanged: null)));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
  });

  testWidgets('a bare switch names itself to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        const AppSwitch(value: true, onChanged: _noop, label: 'Push notifications'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('Push notifications')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('off and on are drawn differently, in both languages', (
    tester,
  ) async {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      await tester.pumpWidget(host(const AppSwitch(value: false, onChanged: _noop), locale: locale));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(AppSwitch),
        matchesGoldenFile('goldens/app_switch_off_${locale.languageCode}.png'),
      );
      await tester.pumpWidget(host(const AppSwitch(value: true, onChanged: _noop), locale: locale));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(AppSwitch),
        matchesGoldenFile('goldens/app_switch_on_${locale.languageCode}.png'),
      );
    }
  });
}

void _noop(bool _) {}
