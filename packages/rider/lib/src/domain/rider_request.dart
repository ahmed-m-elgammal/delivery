/// Where a signed-in account stands on driver mode, as the person who asked
/// sees it: one row in `user_roles` with role 'rider' (0002:20-29).
///
/// [none] is no row at all, a customer who never asked (or who took the request
/// back). [requested] is the row this app writes (0176) and the one Ali
/// decides. [approved] is his yes, and the only state that opens the rider
/// home. [rejected] and [revoked] are his no, and both may ask again: the queue
/// is his, so asking again costs him one tap, and a permanent no would need an
/// appeal the app does not have.
enum RiderRequestState { none, requested, rejected, revoked, approved }

/// What the person can do from the request screen.
extension RiderRequestStateAsk on RiderRequestState {
  /// A request is worth sending: no row yet, or a no that may be asked again.
  bool get canAsk =>
      this == RiderRequestState.none ||
      this == RiderRequestState.rejected ||
      this == RiderRequestState.revoked;

  /// Ali's answer is already in: driver mode is on for this account.
  bool get isRider => this == RiderRequestState.approved;
}

/// The account's own answer: the row it holds, the phone Ali would ring about
/// it, and when it was asked for and decided.
class RiderRequestSnapshot {
  const RiderRequestSnapshot({
    required this.state,
    this.phone,
    this.requestedAt,
    this.decidedAt,
  });

  final RiderRequestState state;

  /// `users.phone`. Ali decides from the name, the email and the phone, so a
  /// request with no number is one nobody can answer.
  final String? phone;

  /// `user_roles.requested_at`: when this request was sent.
  final DateTime? requestedAt;

  /// `user_roles.decided_at`: when Ali approved or refused it.
  final DateTime? decidedAt;

  bool get hasPhone => (phone ?? '').trim().isNotEmpty;

  /// The request may be sent: a state that may ask, and a number to ring.
  bool get canSend => state.canAsk && hasPhone;
}

/// The refusals `request_rider_role` and `cancel_rider_request` (0176) answer
/// with, as their `rider:<code>` errors spell them.
enum RiderRequestRefusalCode { notSignedIn, noPhone, alreadyARider, noRequest }

/// The server said no to the request itself, with one of
/// [RiderRequestRefusalCode]. Anything else the server can answer with (a
/// dropped connection, a 500) is not this, and the screen says its plain
/// "didn't send" line for it.
class RiderRequestRefusal implements Exception {
  const RiderRequestRefusal(this.code);

  final RiderRequestRefusalCode code;
}

/// Reads the caller's own driver-mode row and asks for, or cancels, one. Every
/// call is the account's own: the reads name the signed-in user, and the writes
/// are the server functions that only ever write 'requested' or delete a
/// requested row, never 'approved'.
abstract interface class RiderRequestRepository {
  /// The account's own answer, or [RiderRequestState.none] when there is no row.
  Future<RiderRequestSnapshot> read();

  /// Asks for driver mode and answers the state the server now holds. Throws
  /// [RiderRequestRefusal] when the server refuses the request itself.
  Future<RiderRequestState> request();

  /// Takes a pending request back. Throws [RiderRequestRefusal] when there is
  /// nothing to cancel, or the row is not the caller's own pending one.
  Future<void> cancel();
}
