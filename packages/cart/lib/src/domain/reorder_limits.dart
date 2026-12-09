/// How many vendors the cart may hold, read from the dashboard settings
/// (`multi_vendor_cart_enabled` and `max_vendors_per_cart`, public keys since
/// 0018). Order again reads it for its own decision only: how many vendors it
/// may bring back into the cart. It is not the server's rule and does not
/// replace it: place_order still refuses a cart it will not take, and this
/// only keeps the app from restoring one it knows will be refused.
///
/// The default is one vendor, which is what place_order enforces when the flag
/// is off and what a failed settings read falls back to (AGENTS.md rule 5: the
/// limit is a setting, never a constant in code).
class ReorderLimits {
  const ReorderLimits({this.multiVendor = false, this.maxVendors = 1});

  /// A cart that holds one vendor.
  static const oneVendor = ReorderLimits();

  /// Whether the cart may hold more than one vendor at all.
  final bool multiVendor;

  /// `max_vendors_per_cart` (3 by default, 0010); only read when
  /// [multiVendor] is true.
  final int maxVendors;

  /// How many vendors a reorder may restore. Never less than one: a cap of
  /// zero would restore nothing and read as if the menu were empty.
  int get vendorLimit => multiVendor && maxVendors > 1 ? maxVendors : 1;
}
