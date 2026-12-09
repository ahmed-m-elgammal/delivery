/// The customer's own name and phone: the two fields `save_profile` (0039)
/// writes and the profile editor edits.
class AccountProfile {
  const AccountProfile({this.name, this.phone});

  /// What the customer saved, trimmed; null when the field was never set.
  final String? name;
  final String? phone;
}
