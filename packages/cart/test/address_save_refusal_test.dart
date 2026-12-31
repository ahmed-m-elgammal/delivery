import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// Saving an address at checkout (`add_address`, 0175) is refused for reasons
/// the customer can each act on, and the form used to answer every one of them
/// except five with "The address didn't save. Try again.".
///
/// These are the sentences the form shows instead, one per refusal the server
/// can send, plus the honest fallback for a failure with no reason attached.
class _RefusingPlacement implements OrderPlacement {
  _RefusingPlacement(this.failure);

  final Object failure;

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
  }) async => throw failure;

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

class _NoFix implements LocationService {
  @override
  Future<LocationFix?> currentFix() async => null;

  @override
  Future<LocationFix?> lastKnownFix() async => null;
}

/// Fills the form with a line and a phone the form itself accepts, taps save,
/// and leaves the refusal on screen.
Future<void> _saveAndRead(
  WidgetTester tester,
  Object failure, {
  Locale locale = const Locale('en'),
}) async {
  final l10n = await CartLocalizations.delegate.load(locale);
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: brandTestTheme(),
      localizationsDelegates: const [
        ...CartLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CartLocalizations.supportedLocales,
      home: AddressScreen(
        placement: _RefusingPlacement(failure),
        locationService: _NoFix(),
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.enterText(find.byType(TextField).first, '12 Nile street');
  await tester.enterText(find.byType(TextField).at(1), '01000000001');
  await tester.pumpAndSettle();

  final save = find.text(l10n.addressSave);
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.tap(save);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a line the server refuses: write the address', (tester) async {
    await _saveAndRead(tester, const OrderFailure('add_address:invalid_line'));

    expect(find.text('Write the address.'), findsOneWidget);
  });

  testWidgets('a phone a rider cannot dial: write a phone number', (
    tester,
  ) async {
    await _saveAndRead(tester, const OrderFailure('add_address:invalid_phone'));

    expect(
      find.text('Write a phone number a rider can call.'),
      findsOneWidget,
    );
  });

  testWidgets('a point the server cannot use: the location is not usable', (
    tester,
  ) async {
    await _saveAndRead(
      tester,
      const OrderFailure('add_address:invalid_location'),
    );

    expect(find.text('That location isn\'t usable. Try again.'), findsOneWidget);
  });

  testWidgets('a label over the limit: the name is too long', (tester) async {
    await _saveAndRead(
      tester,
      const OrderFailure('add_address:label_too_long'),
    );

    expect(find.text('That name is too long.'), findsOneWidget);
  });

  testWidgets('door details over the limit: shorten them', (tester) async {
    await _saveAndRead(
      tester,
      const OrderFailure('add_address:details_too_long'),
    );

    expect(
      find.text('The floor, flat, landmark or note is too long. Shorten it.'),
      findsOneWidget,
    );
  });

  testWidgets('the last address allowed: delete one to add another', (
    tester,
  ) async {
    await _saveAndRead(tester, const OrderFailure('add_address:too_many'));

    expect(
      find.text(
        'You\'ve saved all the addresses you can. Delete one to add another.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('signed out: sign in again to save', (tester) async {
    await _saveAndRead(
      tester,
      const OrderFailure('add_address:not_signed_in'),
    );

    expect(
      find.text('Sign in again to save your details.'),
      findsOneWidget,
    );
  });

  // the customer has no users row yet (0175:91), so the address has nothing to
  // point at: "try again" would send them round the same loop
  testWidgets('no profile row: the details come first', (tester) async {
    await _saveAndRead(
      tester,
      const OrderFailure('add_address:profile_incomplete'),
    );

    expect(
      find.text(
        'Your details aren\'t saved yet, so this address can\'t be saved. Add '
        'your name and number first.',
      ),
      findsOneWidget,
    );
  });

  // a table rule that is not the line rule (0156, 0173, 0175): nothing the
  // customer typed is wrong, and the line used to send them to a Help screen
  // this app does not have (Ali, 31 Dec 2026)
  testWidgets('a table rule refuses the save: tell us, and name no screen', (
    tester,
  ) async {
    await _saveAndRead(tester, const OrderFailure('add_address:blocked'));

    expect(
      find.text(
        'This address can\'t be saved right now. Tell us and we\'ll sort it '
        'out.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the Arabic of a refused save names no screen', (tester) async {
    await _saveAndRead(
      tester,
      const OrderFailure('add_address:blocked'),
      locale: const Locale('ar'),
    );

    expect(
      find.text('العنوان ده مش قادرين نحفظه دلوقتي. قولنا وهنظبطه.'),
      findsOneWidget,
    );
  });

  // the table's own rule (0086 addresses_line_is_an_address) refuses a line the
  // function let through: a raw constraint is the line rule, not a mystery
  testWidgets('a line the table refuses: the line rule, not a dead end', (
    tester,
  ) async {
    await _saveAndRead(tester, const OrderFailure('add_address:invalid_line'));

    expect(find.text('Write the address.'), findsOneWidget);
  });

  testWidgets('a failure with no reason: the honest fallback', (tester) async {
    await _saveAndRead(tester, StateError('offline'));

    expect(find.text('The address didn\'t save. Try again.'), findsOneWidget);
  });

  testWidgets('an unknown server code: the honest fallback', (tester) async {
    await _saveAndRead(
      tester,
      const OrderFailure('add_address:brand_new_reason'),
    );

    expect(find.text('The address didn\'t save. Try again.'), findsOneWidget);
  });

  testWidgets('the Arabic form says the same reason in Arabic', (
    tester,
  ) async {
    await _saveAndRead(
      tester,
      const OrderFailure('add_address:too_many'),
      locale: const Locale('ar'),
    );

    expect(
      find.text('وصلت لأقصى عدد عناوين. امسح عنوان عشان تضيف غيره.'),
      findsOneWidget,
    );
  });
}
