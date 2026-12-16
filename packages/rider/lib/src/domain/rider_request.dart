import 'package:core/core.dart';

/// Where a signed-in account stands on driver mode, as the person who asked
/// sees it: one row in `user_roles` with role 'rider' (0002:20-29).
///
/// [none] is no row at all, a customer who never asked (or who took the request
/// back). [requested] is the row this app writes (0178) and the one Ali
/// decides. [approved] is his yes, and the only state that opens the rider
/// home. [rejected] is his no on a request: the person may ask again, after the
/// cooldown the server keeps (0178), because a no that could never be asked
/// again would need an appeal the app does not have. [revoked] is a no on the
/// person, not on a request: driver mode was taken away, and only the team puts
/// it back, so the screen says that and offers no button.
enum RiderRequestState { none, requested, rejected, revoked, approved }

/// What the person can do from the request screen.
extension RiderRequestStateAsk on RiderRequestState {
  /// A request is worth sending: no row yet, or a refusal that may be asked
  /// again. A revoked rider cannot: the team turns driver mode back on from the
  /// queue, so there is no button to press here.
  bool get canAsk =>
      this == RiderRequestState.none || this == RiderRequestState.rejected;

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
    this.generation,
  });

  final RiderRequestState state;

  /// `users.phone`. Ali decides from the name, the email and the phone, so a
  /// request with no number is one nobody can answer.
  final String? phone;

  /// `user_roles.requested_at`: when this request was sent.
  final DateTime? requestedAt;

  /// `user_roles.decided_at`: when Ali approved or refused it.
  final DateTime? decidedAt;

  /// `user_roles.request_generation`: the identity of this application. A
  /// cancel names it, so a phone still showing an older request cannot take
  /// back the newer one.
  final String? generation;

  /// The number as the server accepts it (0181): digits and the separators
  /// people type, at most 24 characters as stored, and 7 to 15 digits to ring.
  /// A stored value that fails any of those is not a number Ali can call, so
  /// the screen keeps the button off rather than letting the server refuse it.
  bool get hasPhone {
    final raw = (phone ?? '').trim();
    if (raw.isEmpty || raw.length > 24) return false;
    if (!RegExp(r'^[0-9 +().-]+$').hasMatch(raw)) return false;
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.length >= 7 && digits.length <= 15;
  }

  /// How long a refused request waits before it may be asked again. The server
  /// keeps the same window (0181, `rider_request_cooldown`) and refuses
  /// anything sooner; this copy only says so before the tap.
  static const Duration askAgainAfter = AppDuration.riderRequestCooldown;

  /// When a refused request may be asked again, or null with no decision to
  /// count from.
  DateTime? get askAgainAt => decidedAt?.add(askAgainAfter);

  /// True while a refusal is still too fresh to ask again. The button waits,
  /// and the screen says why, so a tap is not spent on a refusal the server
  /// was always going to make.
  bool coolingDown(DateTime now) {
    final at = askAgainAt;
    return state == RiderRequestState.rejected && at != null && now.isBefore(at);
  }

  /// The request may be sent: a state that may ask, and a number to ring.
  bool get canSend => state.canAsk && hasPhone;
}

/// The refusals `request_rider_role` and `cancel_rider_request` (0178) answer
/// with, as their `rider:<code>` errors spell them.
enum RiderRequestRefusalCode {
  notSignedIn,
  noPhone,
  alreadyARider,
  noRequest,

  /// The code named a code that cannot be used: wrong, expired, used up or
  /// revoked. One answer for all four, so the screen cannot be asked whether a
  /// code ever existed (0204).
  codeUnusable,

  /// The row moved under this screen: it was cancelled, asked again, or decided
  /// somewhere else, so the application this screen names is not the one there.
  requestChanged,

  /// Driver mode was taken away and only the team puts it back.
  notEligible,

  /// The team turned this account's request down. A code does not overturn
  /// that decision (0206): the refusal is on the account, not the code, so the
  /// screen points at asking again and at the team.
  requestRejected,

  /// A refused request asked again before the cooldown since the decision.
  requestCooldown,
}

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

  /// Takes a pending request back, naming the application this screen shows.
  /// Throws [RiderRequestRefusal] when there is nothing to cancel, when the
  /// application has moved on, or the row is not the caller's own pending one.
  Future<void> cancel({required String generation});

  /// The account's own status only, for the Account row: one column read, no
  /// phone and no dates, because the row only needs to know where it stands.
  Future<RiderRequestState> readRole();
}

/// Redeems a single-use access code that grants driver mode (0204).
///
/// Separate from [RiderRequestRepository] on purpose: a build with no backend
/// has neither, and the request screen must be able to draw the ask flow with no
/// code field at all, which is what every build before this one does.
abstract interface class RiderCodeRedeemer {
  /// Redeems [code] and answers the state the server now holds. Throws
  /// [RiderRequestRefusal] when the server refuses the code itself.
  Future<RiderRequestState> redeem(String code);
}
