/// Which side of the app an approved rider opens.
///
/// A rider is a customer on the same phone: they order food too. The role gate
/// used to send an approved rider to the rider home and nowhere else, so the
/// only way to shop was to sign out, and signing back in put them straight back
/// on the rider side. This is the choice that ends that.
enum RiderSide {
  /// The deliveries assigned to this rider.
  rider,

  /// The customer app, where they order like anyone else.
  customer,
}

/// Where an account's choice of side is kept. It outlives a sign-out: a rider
/// who chose the customer app and signed out lands in the customer app again,
/// not on a rider home with no way back.
abstract interface class RiderSideStore {
  Future<RiderSide?> read(String userId);

  Future<void> write(String userId, RiderSide side);
}
