import 'package:cart/cart.dart';
import 'package:cart/src/presentation/widgets/address_picker_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

import 'cart_test_pump.dart';

/// Changing the delivery address at checkout: the card opens the saved
/// addresses, the pick is the one the order goes to, and in Arabic the sheet is
/// right-to-left while a Latin address keeps its own order (the bug that got
/// past a review on 574 was exactly this, unseen).
class _Book implements AddressBook {
  _Book(this.saved);

  final List<CustomerAddress> saved;

  @override
  Future<List<CustomerAddress>> addresses() async => saved;
}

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

Future<void> _openSheet(WidgetTester tester, Locale locale) async {
  await pumpCart(
    tester,
    locale,
    empty: false,
    size: const Size(1170, 2532),
    addressBook: _Book(const [_home, _work]),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(locale.languageCode == 'ar' ? 'تغيير' : 'Change'));
  await tester.pumpAndSettle();
}

CartViewModel _viewModel(WidgetTester tester) =>
    tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;

Widget _sheet({required bool canAddNew}) => MaterialApp(
  localizationsDelegates: const [
    ...CartLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CartLocalizations.supportedLocales,
  home: Scaffold(
    body: AddressPickerSheet(
      addresses: const [_home],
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

  testWidgets('Change lists the saved addresses and picks one', (tester) async {
    await _openSheet(tester, const Locale('en'));

    expect(find.byType(AddressPickerSheet), findsOneWidget);
    expect(find.text('12 El Salam St, Arish'), findsWidgets);
    expect(find.text('4 Port Said St, Arish'), findsOneWidget);

    await tester.tap(find.text('4 Port Said St, Arish'));
    await tester.pumpAndSettle();

    expect(find.byType(AddressPickerSheet), findsNothing);
    expect(_viewModel(tester).selectedAddress?.id, 'a2');
    // the card now reads the address the order will go to
    expect(find.text('4 Port Said St, Arish'), findsOneWidget);
    expect(find.text('12 El Salam St, Arish'), findsNothing);
  });

  testWidgets(
    'in Arabic the sheet is right to left and the Latin line is not',
    (tester) async {
      await _openSheet(tester, const Locale('ar'));

      expect(
        Directionality.of(tester.element(find.byType(AddressPickerSheet))),
        TextDirection.rtl,
      );
      final line = tester.widget<Text>(find.text('4 Port Said St, Arish'));
      expect(line.textDirection, TextDirection.ltr);
    },
  );

  testWidgets('dismissing the sheet changes nothing', (tester) async {
    await _openSheet(tester, const Locale('en'));

    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();

    expect(find.byType(AddressPickerSheet), findsNothing);
    expect(_viewModel(tester).selectedAddress?.id, 'a1');
  });

  testWidgets('the picker is only offered when there is a backend', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 2532),
    );
    await tester.pumpAndSettle();

    // the card still reads as an address, but nothing claims to be tappable
    expect(
      find.ancestor(of: find.text('Change'), matching: find.byType(TextButton)),
      findsNothing,
    );
  });
}
