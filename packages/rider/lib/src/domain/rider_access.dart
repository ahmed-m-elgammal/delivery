/// What the signed-in account may do in the rider part of the app.
enum RiderAccess {
  /// The account holds an approved rider role (user_roles, AGENTS.md rule 6).
  approved,

  /// Any other account: a customer, a rider whose role is requested, rejected
  /// or revoked.
  notRider,
}

/// Where the rider role is read. The backend's own functions refuse a caller
/// that is not an approved rider; this only decides which home to open.
abstract interface class RiderAccessRepository {
  /// [fresh] skips anything remembered on this device and asks the backend:
  /// right after a sign-in, when the role may just have changed.
  Future<RiderAccess> check({bool fresh = false});
}

/// What this device last learned about one account's rider role.
abstract interface class RiderAccessStore {
  Future<RiderAccess?> read(String userId);

  Future<void> write(String userId, RiderAccess access);
}
