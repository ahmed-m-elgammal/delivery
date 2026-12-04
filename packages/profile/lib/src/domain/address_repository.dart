import 'saved_address.dart';

/// How the saved-addresses screen reads and changes the customer's addresses.
/// Adding an address stays at checkout, where the map pin is.
abstract interface class AddressRepository {
  /// Live addresses, the default first.
  Future<List<SavedAddress>> fetch();

  Future<void> setDefault(String id);

  /// Removes the address from the customer's list. Past orders keep their own
  /// copy of the delivery address.
  Future<void> delete(String id);
}
