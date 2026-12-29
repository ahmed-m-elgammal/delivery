/// One address the customer saved.
class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.line,
    this.label,
    this.phone,
    this.isDefault = false,
    this.latitude,
    this.longitude,
    this.floor,
    this.apartment,
    this.landmark,
    this.note,
  });

  final String id;
  final String line;
  final String? label;
  final String? phone;
  final bool isDefault;

  /// The four parts of the door (0156): the floor, the flat, the building
  /// beside this one and what the customer wants the rider to know. They are
  /// carried here as well as on the checkout's address, because the home
  /// header's picker draws the same card as the checkout does and a card that
  /// showed the door in one place and nothing in the other would be two
  /// answers to the same question.
  final String? floor;
  final String? apartment;
  final String? landmark;
  final String? note;

  /// The address's own point, from the generated columns in 0230. Null when the
  /// address has none (0175): a line without a coordinate is a real state, and
  /// a map must not measure from zero.
  final double? latitude;
  final double? longitude;

  /// Whether this address can be a distance's starting point at all.
  bool get hasPoint => latitude != null && longitude != null;

  SavedAddress copyWith({bool? isDefault}) => SavedAddress(
    id: id,
    line: line,
    label: label,
    phone: phone,
    isDefault: isDefault ?? this.isDefault,
    latitude: latitude,
    longitude: longitude,
    floor: floor,
    apartment: apartment,
    landmark: landmark,
    note: note,
  );
}
