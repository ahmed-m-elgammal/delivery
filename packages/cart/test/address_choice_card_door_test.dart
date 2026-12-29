import 'package:cart/cart.dart';
import 'package:cart/src/presentation/widgets/address_choice_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// The card the customer picks a saved address from. 0156 saves the floor, the
/// flat, the landmark and the note; this card is the only place they are ever
/// read back, so it is where "I typed floor 3 and I cannot see it" was true.
const _withDoor = CustomerAddress(
  id: 'a1',
  line: '12 El Salam St, Arish',
  phone: '01000000001',
  label: 'Home',
  floor: '3',
  apartment: '12',
  landmark: 'by the bakery',
  note: 'call on arrival',
);

const _withoutDoor = CustomerAddress(
  id: 'a2',
  line: '4 Port Said St, Arish',
  phone: '01000000002',
);

Widget _card(CustomerAddress address, {Locale locale = const Locale('en')}) =>
    MaterialApp(
      locale: locale,
      theme: brandTestTheme(),
      localizationsDelegates: const [
        ...CartLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      home: Scaffold(
        body: AddressChoiceCard(
          address: address,
          selected: true,
          onTap: () {},
        ),
      ),
    );

void main() {
  testWidgets('the floor, the flat, the landmark and the note are drawn', (
    tester,
  ) async {
    await tester.pumpWidget(_card(_withDoor));
    expect(find.text('Floor'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Flat'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('by the bakery'), findsOneWidget);
    expect(find.text('call on arrival'), findsOneWidget);
  });

  testWidgets('an address with no door parts leaves no line and no gap', (
    tester,
  ) async {
    await tester.pumpWidget(_card(_withoutDoor));
    expect(find.text('Floor'), findsNothing);
    expect(find.text('Flat'), findsNothing);
    expect(find.byIcon(Icons.place_outlined), findsNothing);
    expect(find.byIcon(Icons.sticky_note_2_outlined), findsNothing);
    // the line and the phone are still there: only the door parts are optional
    expect(find.text('4 Port Said St, Arish'), findsOneWidget);
    expect(find.text('01000000002'), findsOneWidget);
  });

  testWidgets('one door part draws alone, with no label for the missing one', (
    tester,
  ) async {
    await tester.pumpWidget(
      _card(
        const CustomerAddress(
          id: 'a3',
          line: 'A street',
          phone: '01000000003',
          apartment: '12',
        ),
      ),
    );
    expect(find.text('Flat'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Floor'), findsNothing);
  });

  testWidgets('the labels are the Arabic ones in Arabic', (tester) async {
    await tester.pumpWidget(_card(_withDoor, locale: const Locale('ar')));
    expect(find.text('الدور'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('الشقة'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    // the customer's own words are not translated
    expect(find.text('by the bakery'), findsOneWidget);
  });
}
