import 'package:cart/cart.dart';
import 'package:cart/src/presentation/address_save_failure_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// Two findings on the address form: a database rule that is not the line rule
/// was reported as the line rule, and the Save button went dead without a word
/// about what was missing.
class _NoFix implements LocationService {
  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

class _Placement implements OrderPlacement {
  _Placement({this.failure});

  final Object? failure;

  @override
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
  }) async {
    if (failure != null) throw failure!;
    return CustomerAddress(id: 'a1', line: line, phone: phone);
  }

  @override
  Future<CustomerAddress?> defaultAddress() async => null;

  @override
  Future<ProfileStatus> profileStatus() async => const ProfileStatus(
    name: true,
    phone: true,
    address: false,
    complete: false,
  );

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async =>
      profileStatus();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpForm(WidgetTester tester, {Object? failure}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      theme: brandTestTheme(),
      localizationsDelegates: const [
        ...CartLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CartLocalizations.supportedLocales,
      home: AddressScreen(
        placement: _Placement(failure: failure),
        locationService: _NoFix(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  late CartLocalizations en;
  setUp(() async {
    en = await CartLocalizations.delegate.load(const Locale('en'));
  });

  test('a rule that is not the line rule is not called the line rule', () {
    // addresses carries four check constraints (0086, 0156, 0173, 0175); the
    // gateway can only name the one whose name it can read
    final text = addressSaveFailureText(en, code: 'add_address:blocked');

    expect(text, isNot('Write the address.'));
    expect(
      text,
      'This address can\'t be saved right now. Reach us from Help and we\'ll sort '
      'it out.',
    );
  });

  testWidgets('a line that is not an address says so before the save is dead', (
    tester,
  ) async {
    await _pumpForm(tester);

    // '25-' is the row that broke Ali's account: a number and a dash, which is
    // not something a rider can drive to
    await tester.enterText(find.byType(TextField).first, '25-');
    await tester.enterText(find.byType(TextField).at(1), '01000000001');
    await tester.pumpAndSettle();

    expect(find.text('Write the address.'), findsOneWidget);
  });

  testWidgets('a missing phone number says so before the save is dead', (
    tester,
  ) async {
    await _pumpForm(tester);

    await tester.enterText(find.byType(TextField).first, '12 Nile street');
    await tester.pumpAndSettle();

    expect(
      find.text('Write a phone number a rider can call.'),
      findsOneWidget,
    );
  });

  testWidgets('the line hint sits under the line field, not the phone', (
    tester,
  ) async {
    await _pumpForm(tester);
    await tester.enterText(find.byType(TextField).first, '25-');
    await tester.enterText(find.byType(TextField).at(1), '01000000001');
    await tester.pumpAndSettle();

    final hint = tester.getTopLeft(find.text('Write the address.')).dy;
    final line = tester.getTopLeft(find.byType(TextField).first).dy;
    final phone = tester.getTopLeft(find.byType(TextField).at(1)).dy;
    final map = tester.getTopLeft(find.text('Choose on map')).dy;
    // under the line field it is about, and above the phone field
    expect(hint, greaterThan(line));
    expect(hint, lessThan(phone));
    expect(hint, lessThan(map));
  });

  testWidgets('the phone hint sits under the phone field', (tester) async {
    await _pumpForm(tester);
    await tester.enterText(find.byType(TextField).first, '12 Nile street');
    await tester.pumpAndSettle();

    final hint = tester
        .getTopLeft(find.text('Write a phone number a rider can call.'))
        .dy;
    final phone = tester.getTopLeft(find.byType(TextField).at(1)).dy;
    expect(hint, greaterThan(phone));
  });

  testWidgets('a table rule the customer cannot fix says support can', (
    tester,
  ) async {
    await _pumpForm(tester, failure: const OrderFailure('add_address:blocked'));
    await tester.enterText(find.byType(TextField).first, '12 Nile street');
    await tester.enterText(find.byType(TextField).at(1), '01000000001');
    await tester.pumpAndSettle();
    final save = find.text('Save address');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    // the gateway turns the real 23514 into this code (its own test), and the
    // form has to say it without naming a field the customer can fix
    expect(
      find.text(
        'This address can\'t be saved right now. Reach us from Help and we\'ll '
        'sort it out.',
      ),
      findsOneWidget,
    );
    expect(find.text('Write the address.'), findsNothing);
  });

  testWidgets('an untouched form is not nagged', (tester) async {
    await _pumpForm(tester);

    expect(find.text('Write the address.'), findsNothing);
    expect(find.text('Write a phone number a rider can call.'), findsNothing);
  });
}
