import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_contact_buttons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The pair under the vendor info card. A branch can have a phone and no
/// WhatsApp, and the row used to draw both buttons whenever either action was
/// there, leaving a second button that does nothing. A golden would not catch
/// that, because the fixture has the full pair. The row now draws one pair per
/// number, and each button names the number it dials when the page lists more
/// than one.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> frame(
    WidgetTester tester, {
    List<String> numbers = const ['0100 123 4567'],
    bool labelWithNumber = false,
    ValueChanged<String>? onCall,
    ValueChanged<String>? onWhatsApp,
  }) async {
    // taller than the outlined pair used to need: the compact row wraps a long
    // "WhatsApp 0100 123 4567" label onto a second line instead of running off
    // the screen, and two numbers stack two of those rows
    tester.view.physicalSize = const Size(1170, 900);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: VendorContactButtons(
              numbers: numbers,
              labelWithNumber: labelWithNumber,
              onCall: onCall,
              onWhatsApp: onWhatsApp,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a branch with both actions draws both buttons', (tester) async {
    await frame(tester, onCall: (_) {}, onWhatsApp: (_) {});
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
  });

  testWidgets('a phone and no WhatsApp draws Call alone', (tester) async {
    await frame(tester, onCall: (_) {});
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
  });

  testWidgets('WhatsApp and no phone draws WhatsApp alone', (tester) async {
    await frame(tester, onWhatsApp: (_) {});
    expect(find.text('Call'), findsNothing);
    expect(find.text('WhatsApp'), findsOneWidget);
  });

  testWidgets('two numbered rows fit a 320 px phone by wrapping, not by '
      'running off the screen', (tester) async {
    tester.view.physicalSize = const Size(960, 900);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: Scaffold(
          body: VendorContactButtons(
            numbers: const ['0100 123 4567', '02 2345 6789'],
            labelWithNumber: true,
            onCall: (_) {},
            onWhatsApp: (_) {},
          ),
        ),
      ),
    );
    // no RenderFlex overflow is an exception in the test harness, so reaching
    // here is the proof; the labels are all still readable
    expect(find.text('Call 0100 123 4567'), findsOneWidget);
    expect(find.text('Call 02 2345 6789'), findsOneWidget);
    expect(find.text('WhatsApp 0100 123 4567'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a branch with no number draws no row at all', (tester) async {
    await frame(tester, numbers: const []);
    expect(find.text('Call'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.byType(Row), findsNothing);
  });

  testWidgets('every button dials the number it names', (tester) async {
    final dialled = <String>[];
    await frame(
      tester,
      numbers: const ['0100 123 4567', '068 333 4444'],
      labelWithNumber: true,
      onCall: dialled.add,
      onWhatsApp: (_) {},
    );
    expect(find.text('Call 0100 123 4567'), findsOneWidget);
    expect(find.text('Call 068 333 4444'), findsOneWidget);
    await tester.tap(find.text('Call 068 333 4444'));
    expect(dialled, ['068 333 4444']);
  });

  testWidgets('a landline is offered Call alone, the mobile beside it both', (
    tester,
  ) async {
    final chatted = <String>[];
    await frame(
      tester,
      numbers: const ['0100 123 4567', '02 2345 6789'],
      labelWithNumber: true,
      onCall: (_) {},
      onWhatsApp: chatted.add,
    );
    expect(find.text('Call 02 2345 6789'), findsOneWidget);
    expect(find.text('WhatsApp 0100 123 4567'), findsOneWidget);
    // a landline has no WhatsApp, so no button that opens a dead chat
    expect(find.text('WhatsApp 02 2345 6789'), findsNothing);
    await tester.tap(find.text('WhatsApp 0100 123 4567'));
    expect(chatted, ['0100 123 4567']);
  });
}
