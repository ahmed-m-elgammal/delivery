import 'package:cart/cart.dart';
import 'package:orders/orders.dart';

/// How many vendors Order again may restore, read once at start from the
/// dashboard settings `multi_vendor_cart_enabled` and `max_vendors_per_cart`
/// (public keys since 0018, turned back on by 0160).
///
/// The limit is a setting, never a constant in the app (AGENTS.md rule 5), and
/// the same two keys the admin dashboard flips. A failed read falls back to one
/// vendor, which is the shape place_order enforces when the flag is off, so a
/// bad connection can never restore a cart the server would refuse.
Future<ReorderLimits> readReorderLimits(SupabaseOrdersGateway gateway) async {
  try {
    final settings = await gateway.publicSettings(const [
      'multi_vendor_cart_enabled',
      'max_vendors_per_cart',
    ]);
    final cap = settings['max_vendors_per_cart'];
    return ReorderLimits(
      multiVendor: settings['multi_vendor_cart_enabled'] == true,
      maxVendors: cap is num ? cap.toInt() : 1,
    );
  } on Exception {
    return ReorderLimits.oneVendor;
  }
}
