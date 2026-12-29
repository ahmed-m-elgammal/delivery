import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:profile/profile.dart';
import 'package:profile/profile_testing.dart';

/// Two findings on the saved-addresses screen: a blocked write named the address
/// the customer tapped when the broken row could be another one, and a delete
/// whose second step failed told the customer nothing had happened when the
/// address was already gone.
class _DeletesThenLosesTheRace implements AddressRepository {
  List<SavedAddress> _rows = InMemoryAddressRepository.fixture();

  @override
  Future<List<SavedAddress>> fetch() async => List.of(_rows);

  @override
  Future<void> setDefault(String id) async => throw const AddressWriteFailure(
    AddressWriteFailure.conflict,
  );

  /// The row goes, and the default step behind it is what fails.
  @override
  Future<void> delete(String id) async {
    _rows = _rows.where((a) => a.id != id).toList();
    throw const AddressWriteFailure(AddressWriteFailure.defaultAfterDelete);
  }
}

void main() {
  late ProfileLocalizations en;
  late ProfileLocalizations ar;
  setUp(() async {
    en = await ProfileLocalizations.delegate.load(const Locale('en'));
    ar = await ProfileLocalizations.delegate.load(const Locale('ar'));
  });

  test('a blocked write does not blame the address the customer tapped', () {
    // setDefault clears the flag on every live row first, so the row the
    // database refuses can be one the customer never touched
    final text = addressWriteFailureText(en, code: 'blocked');

    expect(text, isNot(contains('This address can\'t be changed')));
    expect(
      text,
      'One of your saved addresses can\'t be changed right now, so this didn\'t '
      'go through. Contact support and we\'ll sort it out.',
    );
  });

  test('a delete that went through says the default is what failed', () {
    expect(
      addressWriteFailureText(en, code: 'default_after_delete'),
      'The address was deleted, but we couldn\'t pick a new default. Choose '
      'one yourself.',
    );
  });

  test('the Arabic for a lost default race spells the word correctly', () {
    expect(
      ar.addressWriteConflict,
      'عنوان تاني بقى الافتراضي في نفس اللحظة. جرّب تاني.',
    );
  });

  test('a delete whose default step failed keeps the delete on screen', () async {
    final vm = SavedAddressesViewModel(
      repository: _DeletesThenLosesTheRace(),
    );
    await vm.load();
    expect(vm.addresses, hasLength(2));

    await vm.remove('a1');

    // the row is gone, so the list has to say so even though the write failed
    expect(vm.addresses!.map((a) => a.id), ['a2']);
    expect(vm.actionFailure, AddressWriteFailure.defaultAfterDelete);
  });
}
