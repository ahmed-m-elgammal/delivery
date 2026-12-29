/// The saved-addresses screen's write failures, said in the customer's
/// language. One place for the mapping, the same shape the cart uses for its
/// checkout refusals, so a new cause is added once and an unknown one falls
/// back to the honest generic line.
library;

import '../../l10n/profile_localizations.dart';
import '../domain/address_write_failure.dart';

/// The line the snackbar shows when a delete or a default change was refused.
///
/// [code] is one of the [AddressWriteFailure] constants, or null when the write
/// failed before it could name a cause.
String addressWriteFailureText(
  ProfileLocalizations l10n, {
  required String? code,
}) => switch (code) {
  AddressWriteFailure.notSignedIn => l10n.addressWriteSignIn,
  // the one-default index (0037) refused the second of two statements, which
  // means another phone set a default in between: nothing the customer typed
  // is wrong, so the retry is the honest line
  AddressWriteFailure.conflict => l10n.addressWriteConflict,
  // a row rule refused the write, and setDefault clears every live row first,
  // so the refused row may be one the customer never tapped
  AddressWriteFailure.blocked => l10n.addressWriteBlocked,
  AddressWriteFailure.defaultAfterDelete => l10n.addressWriteDefaultAfterDelete,
  // the delete landed and the session ended: "choose a new default" is advice
  // they cannot follow until they sign in
  AddressWriteFailure.deleteSignedOut => l10n.addressWriteDeleteSignedOut,
  _ => l10n.actionFailed,
};
