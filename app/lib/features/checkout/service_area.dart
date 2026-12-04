import 'package:orders/orders.dart';

/// The city the app serves as the backend names it in each language
/// (setting service_area_city, 0054). Null when the setting is missing or
/// cannot be read.
Future<Map<String, String>?> readServiceAreaCity(
  SupabaseOrdersGateway gateway,
) async {
  try {
    final settings = await gateway.publicSettings(['service_area_city']);
    final value = settings['service_area_city'];
    if (value is! Map) return null;
    return {
      for (final entry in value.entries)
        if (entry.value is String) '${entry.key}': entry.value as String,
    };
  } on Exception {
    // the cart still opens with its own line
    return null;
  }
}
