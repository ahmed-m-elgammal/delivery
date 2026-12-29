/// The profile gate's refusal codes, said in the customer's language. One place
/// for the mapping, the same shape checkout_failure_text.dart uses for
/// place_order, so a new backend code is added once and an unknown code falls
/// back to the generic line, never to server prose.
library;

import '../../l10n/cart_localizations.dart';

/// The line the gate shows when a save was refused.
///
/// [code] is the backend's own (`save_profile:<code>` from 0039,
/// `add_address:<code>` from 0175), or the gate's own when the failure never
/// reached the server. Every arm names the field that is wrong and why: the
/// form is still in front of the customer, and "that did not save" is not
/// something they can act on.
String profileGateFailureText(
  CartLocalizations l10n, {
  required String? code,
  String? unknown,
}) => switch (code) {
  // the profile half (0039)
  'save_profile:invalid_name' => l10n.profileErrorInvalidName,
  'save_profile:invalid_phone' => l10n.addressErrorInvalidPhone,
  'save_profile:not_signed_in' => l10n.profileErrorSignInAgain,
  // the gate saves the profile before an address, so a signed-in customer
  // with no users row arrives here and never as add_address:profile_incomplete.
  // "Sign in again to save your details" told them nothing they could act on.
  'save_profile:profile_missing' => l10n.profileErrorNoAccount,
  // the address half (0175): the same codes and the same words the address
  // screen next door already uses, so the two screens cannot drift apart
  'add_address:invalid_line' => l10n.addressErrorInvalidLine,
  'add_address:invalid_phone' => l10n.addressErrorInvalidPhone,
  'add_address:invalid_location' => l10n.addressErrorInvalidLocation,
  'add_address:label_too_long' => l10n.addressErrorLabelTooLong,
  'add_address:details_too_long' => l10n.addressErrorDetailsTooLong,
  'add_address:too_many' => l10n.addressErrorTooMany,
  'add_address:not_signed_in' => l10n.profileErrorSignInAgain,
  // a customer who is signed in and has no users row yet: "sign in again" is
  // useless to them, and the address form next door already says what is
  // missing, so both screens use that one line
  'add_address:profile_incomplete' => l10n.addressErrorProfileIncomplete,
  // 0175:182 - two saves raced for the default address and the server refused
  // the loser. Nothing the customer typed is wrong, so "try again" is the
  // honest line and the retry re-picks a default.
  'add_address:default_conflict' => l10n.addressSaveFailed,
  // nothing was sent: the gate could not read what is missing, so there is no
  // field to name and the honest line is the retry
  'profile_status:failed' => l10n.profileErrorStatusFailed,
  'profile_status:not_signed_in' => l10n.profileErrorSignInAgain,
  // the gate's own code for a save that failed before the server answered
  // (view model save catch), so it lands on the generic line on purpose
  'profile:failed' => l10n.profileSaveFailed,
  // [unknown] lets a caller with its own fallback line use this one mapping:
  // the address form says the address did not save, not the profile
  _ => unknown ?? l10n.profileSaveFailed,
};
