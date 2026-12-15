import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';

/// The sentence for the code the server answered with. The caller never picks
/// a sentence from its own state: the server checks its codes in its own order
/// and a rider can meet two at once, so the one that came back is the one
/// shown. [deletion] picks the wording for the deletion request over the one
/// for going offline; [canCallSupport] drops "Call support" when that button
/// is hidden.
String riderRefusalText(
  RiderLocalizations l10n,
  RiderRefusalCode code, {
  required bool deletion,
  required bool canCallSupport,
}) => switch (code) {
  RiderRefusalCode.activePart =>
    deletion ? l10n.riderRefusedDeleteActivePart : l10n.riderRefusedActivePart,
  RiderRefusalCode.cashUnsettled => l10n.riderRefusedCashUnsettled,
  RiderRefusalCode.noRiderRow || RiderRefusalCode.notARider =>
    canCallSupport
        ? l10n.riderRefusedNoRiderRowSupport
        : l10n.riderRefusedNoRiderRow,
  // the shift's three (0188): a start while one runs, an end when none is,
  // and an id that is not the caller's
  RiderRefusalCode.shiftOpen => l10n.riderShiftAlreadyOpen,
  RiderRefusalCode.noOpenShift => l10n.riderShiftNotOpen,
  RiderRefusalCode.noShift => l10n.riderShiftNotYours,
};
