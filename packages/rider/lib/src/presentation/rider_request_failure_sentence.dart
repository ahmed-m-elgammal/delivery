import '../../l10n/rider_localizations.dart';
import '../domain/rider_request.dart';

/// One sentence for a refusal, or null when the refreshed row already says it
/// better: the phone is gone, the row moved, the request is no longer there.
///
/// It sits beside the screen rather than in it because the screen is at the
/// file-size limit, and because a sentence the server can add to is easier to
/// test on its own.
String? riderRequestFailureSentence(
  RiderRequestRefusalCode? refusal,
  RiderLocalizations l10n,
) =>
    switch (refusal) {
      RiderRequestRefusalCode.requestCooldown => l10n.riderRequestCooldown,
      RiderRequestRefusalCode.notEligible => l10n.riderRequestNotEligible,
      RiderRequestRefusalCode.notSignedIn => l10n.riderRequestSendFailed,
      RiderRequestRefusalCode.codeUnusable => l10n.riderRequestCodeUnusable,
      RiderRequestRefusalCode.requestRejected => l10n.riderRequestRejectedCode,
      RiderRequestRefusalCode.noPhone => l10n.riderRequestPhoneNeeded,
      _ => null,
    };
