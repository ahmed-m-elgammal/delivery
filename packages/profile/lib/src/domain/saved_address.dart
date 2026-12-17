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
  });

  final String id;
  final String line;
  final String? label;
  final String? phone;
  final bool isDefault;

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
  );
}
