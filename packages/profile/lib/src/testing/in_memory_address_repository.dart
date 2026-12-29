import '../domain/address_repository.dart';
import '../domain/address_write_failure.dart';
import '../domain/saved_address.dart';

/// Composition-root and test fake (module rule).
class InMemoryAddressRepository implements AddressRepository {
  InMemoryAddressRepository({List<SavedAddress>? addresses, this.fail = false})
    : _addresses = addresses ?? fixture();

  // Labels are text the customer types, so the demo rows hold sample
  // values, not UI copy.
  static const _sampleHome = 'Home';
  static const _sampleWork = 'Work';

  static List<SavedAddress> fixture() => const [
    SavedAddress(
      id: 'a1',
      label: _sampleHome,
      line: '12 El Salam St, Arish',
      phone: '+20 100 123 4567',
      isDefault: true,
    ),
    SavedAddress(
      id: 'a2',
      label: _sampleWork,
      line: '4 Port Said St, Arish',
      phone: '+20 100 123 4567',
    ),
  ];

  /// Makes every call throw, for the error path.
  bool fail;

  /// Thrown by a write instead of the generic error, when a test needs the
  /// cause the screen names. [fail] still has to be on.
  AddressWriteFailure? writeFailure;
  List<SavedAddress> _addresses;

  @override
  Future<List<SavedAddress>> fetch() async {
    if (fail) throw StateError('read failed');
    return List.of(_addresses);
  }

  @override
  Future<void> setDefault(String id) async {
    if (fail) throw writeFailure ?? StateError('write failed');
    _addresses = [for (final a in _addresses) a.copyWith(isDefault: a.id == id)]
      ..sort((a, b) => a.isDefault == b.isDefault ? 0 : (a.isDefault ? -1 : 1));
  }

  @override
  Future<void> delete(String id) async {
    if (fail) throw writeFailure ?? StateError('write failed');
    final wasDefault = _addresses.any((a) => a.id == id && a.isDefault);
    _addresses = _addresses.where((a) => a.id != id).toList();
    if (wasDefault && _addresses.isNotEmpty) {
      await setDefault(_addresses.first.id);
    }
  }
}
