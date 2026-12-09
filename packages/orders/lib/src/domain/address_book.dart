import 'order_placement.dart';

/// Where checkout reads the addresses an order can go to.
///
/// Kept apart from [OrderPlacement] so a screen that only shows the address
/// list needs this and nothing else. Adding an address stays on the address
/// screen, which already owns the map pin and the save.
abstract interface class AddressBook {
  /// Every address the customer saved, the default one first. The customer's
  /// own rows only (row level security), and never a deleted one.
  Future<List<CustomerAddress>> addresses();
}
