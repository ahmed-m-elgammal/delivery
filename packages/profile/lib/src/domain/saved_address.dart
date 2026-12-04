/// One address the customer saved.
class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.line,
    this.label,
    this.phone,
    this.isDefault = false,
  });

  final String id;
  final String line;
  final String? label;
  final String? phone;
  final bool isDefault;

  SavedAddress copyWith({bool? isDefault}) => SavedAddress(
    id: id,
    line: line,
    label: label,
    phone: phone,
    isDefault: isDefault ?? this.isDefault,
  );
}
