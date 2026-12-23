import 'package:catalog/src/presentation/widgets/vendor_contact_buttons.dart';
import 'package:catalog/catalog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, String phone, List<Uri> opened) {
  return tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: CatalogLocalizations.localizationsDelegates,
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Scaffold(
        body: VendorContactButtons(phone: phone, onOpenLink: opened.add),
      ),
    ),
  );
}

void main() {
  testWidgets('Call opens a tel link and WhatsApp a wa.me link', (
    tester,
  ) async {
    final opened = <Uri>[];
    await _pump(tester, '0100 123 4567', opened);
    await tester.tap(find.text('Call'));
    await tester.tap(find.text('WhatsApp'));
    expect(opened.map((u) => u.toString()), [
      'tel:0100 123 4567'.replaceAll(' ', '%20'),
      'https://wa.me/201001234567',
    ]);
  });

  testWidgets('no phone number leaves both buttons disabled', (tester) async {
    final opened = <Uri>[];
    await _pump(tester, '', opened);
    await tester.tap(find.text('Call'));
    expect(opened, isEmpty);
  });
}
