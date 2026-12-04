/// The rows the ordering path needs from the backend, as plain maps, so the
/// repository can be tested with no network.
library;

abstract interface class OrdersGateway {
  /// The signed-in customer's own addresses (RLS limits this to them), the
  /// default first.
  Future<List<Map<String, dynamic>>> addresses();

  /// `place_order` (0035): the server prices the order and returns its id.
  Future<String> placeOrder({
    required String addressId,
    required List<Map<String, dynamic>> lines,
    String? promoCode,
  });

  /// `cancel_order` (0036): the server re-checks the window and acceptance.
  Future<void> cancelOrder({required String orderId, String reason});

  /// The customer's own orders, newest first, each with its parts, their item
  /// lines and each part's vendor name (RLS limits this to their own).
  Future<List<Map<String, dynamic>>> orders({int limit = 20});

  /// One order with its parts, item lines and every status event, or null when
  /// it is not the caller's.
  Future<Map<String, dynamic>?> order(String orderId);

  /// `status_steps` for every flow, ordered by position: the app renders
  /// whatever the dashboard configured (schema-v1 section 4).
  Future<List<Map<String, dynamic>>> statusSteps();

  /// The public settings the orders screen needs by name (`cancel_window_min`,
  /// `help_whatsapp_number`); keys that are not public stay unreadable.
  Future<Map<String, dynamic>> publicSettings(List<String> keys);
}
