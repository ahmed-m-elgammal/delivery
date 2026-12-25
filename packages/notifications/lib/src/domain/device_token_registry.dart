/// Where device tokens are stored for the signed-in customer.
abstract interface class DeviceTokenRegistry {
  /// Registers this phone's token for the signed-in customer and answers
  /// whether it now belongs to one. False means there was nothing to register
  /// it for, such as a guest session (0039 gives guests no profile row), and
  /// the caller must try again after a real sign-in.
  ///
  /// [locale] is the language this phone reads, ar or en (0338). The server
  /// uses it to pick which stored sentence an announcement carries.
  Future<bool> register(String token, String platform, {String? locale});

  Future<void> unregister(String token);
}
