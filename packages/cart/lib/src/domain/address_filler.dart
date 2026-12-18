import 'package:location/location.dart';
import 'package:orders/orders.dart';

import 'address_corrections.dart';
import 'address_fill.dart';

/// The line for a point, from the cheapest source that knows one.
///
/// The order is the whole point of this class:
/// 1. what the customer wrote when they corrected a proposal at this spot,
///    because their words beat the map's;
/// 2. a saved address within [savedAddressRadiusM], which costs nothing and is
///    exact for a door they have already described;
/// 3. the geocoder, which in Arish mostly names the town and nothing else.
///
/// Every source is silent on failure. A store that cannot be read, a list that
/// cannot be fetched or a geocoder that is down costs the customer the typing
/// they do today, never an error on the form.
class AddressFiller {
  const AddressFiller({
    required this.geocoder,
    this.book,
    this.corrections = const NoAddressCorrections(),
  });

  /// How a point is named.
  final ReverseGeocoder geocoder;

  /// The addresses the customer already saved, when the build has them.
  final AddressBook? book;

  /// Where a line the customer corrected is kept.
  final AddressCorrections corrections;

  /// What this point can fill.
  Future<AddressFill> at(LocationFix point) async {
    final remembered = await _rememberedAt(point);
    if (remembered != null) return AddressFill(line: remembered);

    final saved = await _savedAt(point);
    final savedLine = saved?.line.trim();
    if (savedLine != null && savedLine.isNotEmpty) {
      return AddressFill(line: savedLine);
    }

    final place = await _geocodedAt(point);
    if (place == null) return const AddressFill();
    return AddressFill(
      line: place.line,
      cityOnly: place.line == null && place.areaName != null,
    );
  }

  Future<String?> _rememberedAt(LocationFix point) async {
    try {
      return await corrections.lineAt(point);
    } on Object {
      return null;
    }
  }

  Future<CustomerAddress?> _savedAt(LocationFix point) async {
    final book = this.book;
    if (book == null) return null;
    try {
      return savedAddressAt(await book.addresses(), point);
    } on Object {
      return null;
    }
  }

  Future<GeocodedPlace?> _geocodedAt(LocationFix point) async {
    try {
      return await geocoder.at(point);
    } on Object {
      // a geocode is a convenience, and this is the seam where one that throws
      // is stopped: the form never shows its failure
      return null;
    }
  }
}
