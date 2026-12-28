/// The rows the ordering path needs from the backend, as plain maps, so the
/// repository can be tested with no network.
library;

import '../domain/order_placement.dart';

abstract interface class OrdersGateway {
  /// The signed-in customer's own addresses (RLS limits this to them), the
  /// default first.
  Future<List<Map<String, dynamic>>> addresses();

  /// `add_address` (0037, 0175): saves the customer's address and returns its
  /// id. The server builds the point and owns which address is the default.
  /// Both coordinates null is a typed address with no point, which 0175 allows;
  /// one of them alone is refused as `add_address:invalid_location`.
  Future<String> addAddress({
    required String line,
    required String phone,
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
  });

  /// `profile_status` (0039): what the profile is missing, in one answer.
  Future<Map<String, dynamic>> profileStatus();

  /// `save_profile` (0039): the one writer for the customer's name and phone.
  /// Both optional; returns the new status.
  Future<Map<String, dynamic>> saveProfile({String? name, String? phone});

  /// `place_order` (0035, 0045): the server prices the order and returns its
  /// id. A pickup order sends no address (`p_address_id` null).
  /// The fee and total the server would charge for these lines (0079), for the
  /// address the order will go to: the one checkout picked, or the customer's
  /// default when it names none.
  /// The times this bag can be ordered for (0354), as the server's own answer.
  Future<List<dynamic>> scheduleSlots(List<String> vendorIds);

  Future<Map<String, dynamic>> quoteCart({
    required List<Map<String, dynamic>> lines,
    required String fulfilment,
    String? addressId,
  });

  Future<String> placeOrder({
    required String? addressId,
    required List<Map<String, dynamic>> lines,
    String? promoCode,
    Fulfilment fulfilment = Fulfilment.delivery,
    String? idempotencyKey,
    String? note,
    DateTime? scheduledFor,
    int? expectedTotalPiasters,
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

  /// `order_estimate` (0220): the delivery estimate for one of the caller's own
  /// orders, with the sentence the screen prints in each language. Every field
  /// is null when there is nothing to estimate, which is not an error.
  Future<Map<String, dynamic>> orderEstimate(String orderId);
}
