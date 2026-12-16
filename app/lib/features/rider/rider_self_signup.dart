import 'package:orders/orders.dart';

/// Whether the app shows the "become a rider" row, read once at startup from
/// the dashboard setting `rider_self_signup_enabled` (0204).
///
/// Off is what every build before this one does, and off is the default in the
/// database. A failed read leaves it off: a row nobody asked for is the wrong
/// way to fail, and the setting is a door rather than a permission.
Future<bool> readRiderSelfSignup(SupabaseOrdersGateway gateway) async {
  try {
    final settings = await gateway.publicSettings(const [
      'rider_self_signup_enabled',
    ]);
    return settings['rider_self_signup_enabled'] == true;
  } on Exception {
    return false;
  }
}
