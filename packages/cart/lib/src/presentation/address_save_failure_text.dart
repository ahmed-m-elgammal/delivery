/// The address form's refusal codes, said in the customer's language.
///
/// The form used to map five of them and answer everything else with "The
/// address didn't save. Try again.", so `too_many`, `not_signed_in`,
/// `profile_incomplete` and a raw database refusal all read the same. The
/// codes and the words are the ones the profile gate next door already uses
/// (profile_gate_failure_text.dart), so the two screens cannot drift apart.
library;

import '../../l10n/cart_localizations.dart';
import 'profile_gate_failure_text.dart';

/// The line the address form shows under the fields when a save was refused.
///
/// [code] is the backend's own (`add_address:<code>` from 0175), or the form's
/// own when the save never reached the server.
String addressSaveFailureText(CartLocalizations l10n, {required String? code}) {
  // 0175:91 - the customer has no users row for the address to point at, so
  // "sign in again" is not the answer: the details have to be saved first
  if (code == 'add_address:profile_incomplete') {
    return l10n.addressErrorProfileIncomplete;
  }
  // a table rule that is not the line rule (0156, 0173, 0175): nothing the
  // customer typed is wrong, so no field is named
  if (code == 'add_address:blocked') return l10n.addressErrorBlocked;
  return profileGateFailureText(
    l10n,
    code: code,
    unknown: l10n.addressSaveFailed,
  );
}
