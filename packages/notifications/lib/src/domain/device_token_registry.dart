/// Where device tokens are stored for the signed-in customer.
abstract interface class DeviceTokenRegistry {
  /// Registers this phone's token for the signed-in customer and answers
  /// whether it now belongs to one. False means there was nothing to register
  /// it for, such as a guest session (0039 gives guests no profile row), and
  /// the caller must try again after a real sign-in.
  Future<bool> register(String token, String platform);

  Future<void> unregister(String token);
}
