import 'location_fix.dart';

/// What a reverse geocode can say about a point.
///
/// Deliberately only the parts a coordinate can know: a street, a house number
/// when one exists, and the area around it. A geocode cannot supply a phone
/// number, a floor, an apartment, a landmark or a note - those are the
/// customer's own knowledge, and nothing here may start inventing them.
class GeocodedPlace {
  const GeocodedPlace({this.road, this.houseNumber, this.area, this.city});

  /// The street's name, or null when the provider has no street at this point.
  ///
  /// Always the Arabic name: the worker asks every provider for it, whatever
  /// language the app is in, because this is the line a rider reads at the
  /// door. The same point answers "شارع الساحه" to an Arabic request and "Al
  /// Saha Street" to an English one, and only one of them is useful to the
  /// person delivering.
  final String? road;

  /// The building number, when the provider has one. In Egypt it usually does
  /// not, and that is not a failure.
  final String? houseNumber;

  /// The neighbourhood or district, when the provider names one.
  ///
  /// Not the address form's label field: that one is the customer's own name
  /// for the place (Home, Work), and a district in it is a name the rider
  /// cannot use and the customer did not choose.
  final String? area;

  final String? city;

  /// The street line, or null when there is no street to name.
  ///
  /// It never falls back to the city. A line that says "Arish" passes the app's
  /// own address rule (and the database's) and would put a rider on a street
  /// nobody chose, which is worse than an empty field the customer fills in.
  String? get line {
    final street = _clean(road);
    if (street == null) return null;
    final number = _clean(houseNumber);
    return number == null ? street : '$number $street';
  }

  /// The area or the city, whichever the provider named, or null when it named
  /// neither.
  ///
  /// What the form says when there is no street to fill: "only the city was
  /// found here" is a better answer than an empty field the customer cannot
  /// tell apart from a geocoder that never ran.
  String? get areaName => _clean(area) ?? _clean(city);

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  /// The shape our own endpoint returns: provider-neutral names, so swapping
  /// the provider behind it does not change the app.
  static GeocodedPlace? fromJson(Object? json) {
    if (json is! Map) return null;
    String? text(Object? value) => value is String ? value : null;
    final place = GeocodedPlace(
      road: text(json['road']),
      houseNumber: text(json['houseNumber']),
      area: text(json['area']),
      city: text(json['city']),
    );
    return place.line == null && place.areaName == null ? null : place;
  }
}

/// Turns a point into the little a point can know about itself.
///
/// Every implementation answers null rather than failing: the address form
/// works without a geocode, so a provider that is down, slow or unconfigured
/// must cost the customer nothing but the typing they do today.
abstract interface class ReverseGeocoder {
  Future<GeocodedPlace?> at(LocationFix point);
}

/// Used where nothing is configured: answers nothing, asks nobody.
class NoReverseGeocoder implements ReverseGeocoder {
  const NoReverseGeocoder();

  @override
  Future<GeocodedPlace?> at(LocationFix point) async => null;
}
