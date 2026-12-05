import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:profile/profile.dart';
import 'package:profile/src/presentation/widgets/address_tile.dart';

/// A saved address typed in Latin, read on the Arabic screen. Without
/// isolation the line reverses, so the street number lands at the end.
void main() {
  testWidgets('in Arabic a Latin saved address keeps its own order', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          ...ProfileLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ProfileLocalizations.supportedLocales,
        home: Scaffold(
          body: AddressTile(
            address: const SavedAddress(id: 'a1', line: '12 Nile St, Giza'),
            enabled: true,
            onMakeDefault: () {},
            onDelete: () {},
          ),
        ),
      ),
    );
    expect(
      Directionality.of(tester.element(find.byType(AddressTile))),
      TextDirection.rtl,
    );
    final text = tester.widget<Text>(find.text('12 Nile St, Giza'));
    expect(text.textDirection, TextDirection.ltr);
  });
}
