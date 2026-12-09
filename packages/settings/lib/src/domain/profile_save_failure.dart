/// A profile save the server refused, carrying the backend's own code
/// (`save_profile:invalid_phone`), never server prose. The screen maps the
/// code to a localized line.
class ProfileSaveFailure implements Exception {
  const ProfileSaveFailure(this.code);

  final String code;
}
