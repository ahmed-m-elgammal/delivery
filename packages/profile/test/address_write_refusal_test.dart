import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:profile/profile.dart';
import 'package:profile/profile_testing.dart';

/// Deleting a saved address, or making one the default, failed with "That did
/// not go through. Try again." whatever went wrong: a session that ended, a
/// default another phone set at the same moment, or a row the line rule (0086)
/// will not let the database update.
///
/// Each cause has its own line now, and a failure with no cause attached keeps
/// the generic one.
class _RefusingRepository implements AddressRepository {
  _RefusingRepository(this.failure);

  final Object failure;

  @override
  Future<List<SavedAddress>> fetch() async =>
      InMemoryAddressRepository.fixture();

  @override
  Future<void> setDefault(String id) async => throw failure;

  @override
  Future<void> delete(String id) async => throw failure;
}

Future<void> _pump(
  WidgetTester tester,
  Object failure, {
  Locale locale = const Locale('en'),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        ...ProfileLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: ProfileLocalizations.supportedLocales,
      home: SavedAddressesScreen(repository: _RefusingRepository(failure)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('the sentence for each cause', () {
    late ProfileLocalizations en;
    setUp(() async {
      en = await ProfileLocalizations.delegate.load(const Locale('en'));
    });

    test('a session that ended says to sign in again', () {
      expect(
        addressWriteFailureText(en, code: 'not_signed_in'),
        'Sign in again to change your addresses.',
      );
    });

    test('a default set at the same moment says to try again', () {
      expect(
        addressWriteFailureText(en, code: 'conflict'),
        'Another address became the default at the same moment. Try again.',
      );
    });

    test('a row a table rule will not update says support can sort it', () {
      // the blocked row can be one the customer never tapped, so the line does
      // not say "this address"
      expect(
        addressWriteFailureText(en, code: 'blocked'),
        'One of your saved addresses can\'t be changed right now, so this '
        'didn\'t go through. Contact support and we\'ll sort it out.',
      );
    });

    test('a failure with no cause keeps the honest generic line', () {
      expect(
        addressWriteFailureText(en, code: null),
        'That did not go through. Try again.',
      );
      expect(
        addressWriteFailureText(en, code: 'failed'),
        'That did not go through. Try again.',
      );
    });
  });

  group('the view model keeps the cause', () {
    test('a refused delete keeps its cause', () async {
      final vm = SavedAddressesViewModel(
        repository: _RefusingRepository(const AddressWriteFailure('blocked')),
      );
      await vm.load();
      await vm.remove('a1');
      expect(vm.actionFailure, 'blocked');
    });

    test('a refused default keeps its cause', () async {
      final vm = SavedAddressesViewModel(
        repository: _RefusingRepository(const AddressWriteFailure('conflict')),
      );
      await vm.load();
      await vm.makeDefault('a2');
      expect(vm.actionFailure, 'conflict');
    });

    test('a failure with no cause is the generic one', () async {
      final vm = SavedAddressesViewModel(
        repository: _RefusingRepository(StateError('offline')),
      );
      await vm.load();
      await vm.remove('a1');
      expect(vm.actionFailure, 'failed');
    });
  });

  group('the screen says it', () {
    testWidgets('a blocked delete says support can sort it', (tester) async {
      await _pump(tester, const AddressWriteFailure('blocked'));
      await tester.tap(find.text('Delete').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'One of your saved addresses can\'t be changed right now, so this '
          'didn\'t go through. Contact support and we\'ll sort it out.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a refused default says another one won the race', (
      tester,
    ) async {
      await _pump(tester, const AddressWriteFailure('conflict'));
      await tester.tap(find.text('Use for orders'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Another address became the default at the same moment. Try again.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a failure with no cause keeps the generic line', (
      tester,
    ) async {
      await _pump(tester, StateError('offline'));
      await tester.tap(find.text('Use for orders'));
      await tester.pumpAndSettle();

      expect(find.text('That did not go through. Try again.'), findsOneWidget);
    });

    testWidgets('the Arabic list says it in Arabic', (tester) async {
      await _pump(
        tester,
        const AddressWriteFailure('blocked'),
        locale: const Locale('ar'),
      );
      await tester.tap(find.text('امسح').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('امسح').last);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'عنوان من عناوينك مش قادرين نعدّله دلوقتي، فالتغيير ما تمّش. كلّم الدعم '
          'وهنظبطه.',
        ),
        findsOneWidget,
      );
    });
  });
}
