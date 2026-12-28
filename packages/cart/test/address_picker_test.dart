import 'package:cart/cart.dart';
import 'package:cart/src/presentation/widgets/address_picker_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';


/// Changing the delivery address at checkout: the card opens the saved
/// addresses, the pick is the one the order goes to, and in Arabic the sheet is
/// right-to-left while a Latin address keeps its own order (the bug that got
/// past a review on 574 was exactly this, unseen).
const _home = CustomerAddress(
  id: 'a1',
  line: '12 El Salam St, Arish',
  phone: '01000000001',
  label: 'Home',
  isDefault: true,
);

const _work = CustomerAddress(
  id: 'a2',
  line: '4 Port Said St, Arish',
  phone: '01000000002',
  label: 'Work',
);

Widget _sheet({
  required bool canAddNew,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    ...CartLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CartLocalizations.supportedLocales,
  home: Scaffold(
    body: AddressPickerSheet(
      addresses: const [_home, _work],
      selectedId: 'a1',
      canAddNew: canAddNew,
    ),
  ),
);

void main() {
  // the home header opens this same sheet, and a build with no address book
  // has no address screen behind it, so the button is left out there
  testWidgets('no new-address button when there is nowhere to add one', (
    tester,
  ) async {
    await tester.pumpWidget(_sheet(canAddNew: false));

    expect(find.text('Add a new address'), findsNothing);
    expect(find.text('12 El Salam St, Arish'), findsOneWidget);
  });

  testWidgets('checkout keeps the new-address button', (tester) async {
    await tester.pumpWidget(_sheet(canAddNew: true));

    expect(find.text('Add a new address'), findsOneWidget);
  });

  testWidgets(
    'in Arabic the sheet is right to left and the Latin line is not',
    (tester) async {
      await tester.pumpWidget(_sheet(canAddNew: true, locale: const Locale('ar')));
      await tester.pumpAndSettle();

      expect(
        Directionality.of(tester.element(find.byType(AddressPickerSheet))),
        TextDirection.rtl,
      );
      final line = tester.widget<Text>(find.text('4 Port Said St, Arish'));
      expect(line.textDirection, TextDirection.ltr);
    },
  );
}
