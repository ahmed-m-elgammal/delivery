import 'package:orders/orders.dart';

import '../../l10n/app_localizations.dart';

/// The area the backend says it serves, as it names it in each language
/// (settings service_area_city and service_area_governorate, 0054).
///
/// Both are read together, and neither is assumed: an address is a street in a
/// city inside a governorate, and the app names only the parts the dashboard
/// actually holds. Nothing here names a place of its own.
class ServiceArea {
  const ServiceArea({required this.city, required this.governorate});

  /// The city's name per language code, empty when the setting is missing.
  final Map<String, String> city;

  /// The governorate's name per language code, empty when it is missing.
  final Map<String, String> governorate;

  bool get isEmpty => city.isEmpty && governorate.isEmpty;
}

/// The area the app serves, or null when the backend holds neither name (or
/// cannot be read at all): checkout then shows no place rather than one the
/// dashboard never named.
Future<ServiceArea?> readServiceArea(SupabaseOrdersGateway gateway) async {
  try {
    final settings = await gateway.publicSettings(const [
      'service_area_city',
      'service_area_governorate',
    ]);
    final area = ServiceArea(
      city: _names(settings['service_area_city']),
      governorate: _names(settings['service_area_governorate']),
    );
    return area.isEmpty ? null : area;
  } on Exception {
    // the cart still opens with its own line
    return null;
  }
}

/// One setting's two languages, as the app reads them. A value that is not a
/// map of strings reads as no name at all, never as a guess.
Map<String, String> _names(Object? value) {
  if (value is! Map) return const {};
  return {
    for (final entry in value.entries)
      if (entry.value is String) '${entry.key}': entry.value as String,
  };
}

/// The service area as one line in [languageCode]: the city and the governorate
/// as that language joins them, the one name that exists when only one does,
/// and null when neither does, so a screen draws no line instead of a guess.
String? serviceAreaLine(
  ServiceArea? area,
  String languageCode,
  AppLocalizations l10n,
) {
  final city = area?.city[languageCode];
  final governorate = area?.governorate[languageCode];
  if (city != null && governorate != null) {
    return l10n.serviceAreaLine(city, governorate);
  }
  return city ?? governorate;
}
