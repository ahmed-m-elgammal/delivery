import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_contact_buttons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The pair under the vendor info card. A branch can have a phone and no
/// WhatsApp, and the row used to draw both buttons whenever either action was
/// there, leaving a second button that does nothing. A golden would not catch
/// that, because the fixture has the full pair.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> frame(
    WidgetTester tester, {
    VoidCallback? onCall,
    VoidCallback? onWhatsApp,
  }) async {
    tester.view.physicalSize = const Size(1170, 420);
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
              onCall: onCall,
              onWhatsApp: onWhatsApp,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a branch with both actions draws both buttons', (tester) async {
    await frame(tester, onCall: () {}, onWhatsApp: () {});
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
  });

  testWidgets('a phone and no WhatsApp draws Call alone', (tester) async {
    await frame(tester, onCall: () {});
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
  });

  testWidgets('WhatsApp and no phone draws WhatsApp alone', (tester) async {
    await frame(tester, onWhatsApp: () {});
    expect(find.text('Call'), findsNothing);
    expect(find.text('WhatsApp'), findsOneWidget);
  });

  testWidgets('a branch with no number draws no row at all', (tester) async {
    await frame(tester);
    expect(find.text('Call'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.byType(Row), findsNothing);
  });
}
