import 'rider_notifications.dart';
import 'rider_shift.dart';

/// The rider's own profile row: what the header shows and whether a deletion
/// request is already in. There is no photo column on `users`, so the header
/// shows initials or an icon.
class RiderProfile {
  const RiderProfile({this.name, this.phone, this.deletionRequestedAt});

  final String? name;
  final String? phone;

  /// Set once the rider asked for deletion (`users.deletion_requested_at`).
  final DateTime? deletionRequestedAt;

  String? get cleanName => _clean(name);
  String? get cleanPhone => _clean(phone);
  bool get deletionRequested => deletionRequestedAt != null;
}

String? _clean(String? value) {
  final v = value?.trim();
  return v == null || v.isEmpty ? null : v;
}

/// The reasons the server refuses a rider's write, as its `rider:<code>`
/// errors spell them. The screen shows the sentence of whichever code came
/// back, never the client's own guess at which one matters more: the server
/// checks the codes in its own order and the two can overlap.
///
/// [shiftOpen], [noOpenShift] and [noShift] are 0188's three. They exist
/// because a start and an end are asked for by name: a second start is refused
/// rather than quietly given a second period, and an end with nothing running
/// is refused rather than reported as done.
enum RiderRefusalCode {
  activePart,
  cashUnsettled,
  noRiderRow,
  notARider,
  shiftOpen,
  noOpenShift,
  noShift,
}

/// The server said no, with one of [RiderRefusalCode].
class RiderRefusal implements Exception {
  const RiderRefusal(this.code);

  final RiderRefusalCode code;
}

/// Reads and writes the rider's own account: profile, the online toggle and
/// the deletion request. Writes go through the server's functions only.
///
/// There is no read of `is_online` here any more (0188): the flag and the shift
/// are one fact, so it arrives with the shift ([RiderShift.isOnline]) in one
/// call rather than as a second read that could straddle a write.
abstract interface class RiderAccountRepository {
  Future<RiderProfile> loadProfile();

  /// `set_rider_online`. Returns the state the server accepted. Throws
  /// [RiderRefusal] when the server refuses.
  Future<bool> setOnline({required bool online});

  /// `request_my_account_deletion`. Returns when the request was recorded.
  /// Throws [RiderRefusal] when the server refuses.
  Future<DateTime> requestDeletion();

  /// The support contacts the dashboard configures. A missing one is null.
  /// Only `help_whatsapp_number` exists as a setting today; there is no phone
  /// setting, so a rider has no number to call.
  Future<RiderSupport> loadSupport();
}

/// Where a rider can reach support. Either may be null; a null one hides its
/// button.
class RiderSupport {
  const RiderSupport({this.phone, this.whatsapp});

  final String? phone;
  final String? whatsapp;

  /// The chat link that opens support with [message] already written, or null
  /// when the dashboard has configured no number. Same `wa.me` shape the help
  /// module builds for customers (rules-v1 6.2).
  Uri? whatsappLink(String message) {
    final digits = whatsapp;
    if (digits == null || digits.isEmpty) return null;
    final text = message.trim();
    return Uri.https('wa.me', '/$digits', text.isEmpty ? null : {'text': text});
  }
}

/// Everything the rider's account screens need from outside the module, given
/// by the composition root. A null seam hides the control that depends on it.
class RiderAccountServices {
  const RiderAccountServices({
    required this.account,
    required this.shifts,
    required this.onLanguageSelected,
    this.support = const RiderSupport(),
    this.onCall,
    this.onOpenLink,
    this.canOpenLink,
    this.versionLabel,
    this.notifications,
  });

  final RiderAccountRepository account;

  /// The rider's own shift (0188). It rides this seam because the presence
  /// control reads it and that control belongs to the rider's own account
  /// surface, not because a profile row needs it.
  final RiderShiftRepository shifts;

  /// Saves the language and applies it to the running app.
  final Future<void> Function(String languageCode) onLanguageSelected;
  final RiderSupport support;

  /// Dials a phone number; null when no dialler is wired.
  final void Function(String phone)? onCall;

  /// Opens a web link (WhatsApp); null when none is wired.
  final void Function(Uri link)? onOpenLink;

  /// Asks the phone whether it can open [link] at all. Null means no check is
  /// needed. A false answer hides the button, so a tap never does nothing.
  final Future<bool> Function(Uri link)? canOpenLink;

  /// The app version, already formatted ("1.4.0"); null hides the line.
  final String? versionLabel;

  /// The phone's order notifications; null hides the switch that turns them on.
  final RiderNotifications? notifications;

  bool get canCall => support.phone != null && onCall != null;
}
