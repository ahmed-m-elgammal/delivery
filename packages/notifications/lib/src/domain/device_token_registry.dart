/// Where device tokens are stored for the signed-in customer.
abstract interface class DeviceTokenRegistry {
  Future<void> register(String token, String platform);
  Future<void> unregister(String token);
}
