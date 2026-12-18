import 'package:location/location.dart';

/// What the customer fixed, kept so the form does not propose it again.
///
/// A geocoder can be wrong the same way every time at one spot: the street
/// behind the building, or a name written differently from the one on the door.
/// When the customer edits a line this form proposed, their edit is the answer
/// for that spot, and tapping "use my location" there again has to offer their
/// line rather than the map's.
abstract interface class AddressCorrections {
  /// The line the customer last wrote at this point's cell, or null.
  Future<String?> lineAt(LocationFix point);

  /// Keeps [line] as the answer for this point's cell.
  Future<void> remember(LocationFix point, String line);
}

/// A build with nowhere to keep them: remembers nothing, proposes nothing.
class NoAddressCorrections implements AddressCorrections {
  const NoAddressCorrections();

  @override
  Future<String?> lineAt(LocationFix point) async => null;

  @override
  Future<void> remember(LocationFix point, String line) async {}
}
