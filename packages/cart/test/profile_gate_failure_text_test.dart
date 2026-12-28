import 'package:cart/l10n/cart_localizations_ar.dart';
import 'package:cart/l10n/cart_localizations_en.dart';
import 'package:cart/src/presentation/profile_gate_failure_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// The gate used to answer every refusal with one sentence, so a customer who
/// typed the phone wrong was told "that did not save" and had nothing to fix.
/// Each code now names its own field, in both languages, and an unknown code
/// still falls back to the generic line rather than to server prose.
void main() {
  final en = CartLocalizationsEn();
  final ar = CartLocalizationsAr();

  test('each refusal names the field that is wrong, in both languages', () {
    final expected = <String, String>{
      'save_profile:invalid_phone': en.addressErrorInvalidPhone,
      'save_profile:invalid_name': en.profileErrorInvalidName,
      'save_profile:profile_missing': en.profileErrorSignInAgain,
      'save_profile:not_signed_in': en.profileErrorSignInAgain,
      'add_address:invalid_line': en.addressErrorInvalidLine,
      'add_address:invalid_phone': en.addressErrorInvalidPhone,
      'add_address:invalid_location': en.addressErrorInvalidLocation,
      'add_address:label_too_long': en.addressErrorLabelTooLong,
      'add_address:details_too_long': en.addressErrorDetailsTooLong,
      'add_address:too_many': en.addressErrorTooMany,
      'add_address:profile_incomplete': en.profileErrorSignInAgain,
      'add_address:not_signed_in': en.profileErrorSignInAgain,
      'profile_status:failed': en.profileErrorStatusFailed,
    };
    for (final entry in expected.entries) {
      expect(
        profileGateFailureText(en, code: entry.key),
        entry.value,
        reason: entry.key,
      );
      // the Arabic line is a translation, not the English one
      expect(
        profileGateFailureText(ar, code: entry.key),
        isNot(entry.value),
        reason: entry.key,
      );
      // and none of them is the one sentence the gate used to show for all
      expect(
        profileGateFailureText(en, code: entry.key),
        isNot(en.profileSaveFailed),
        reason: entry.key,
      );
    }
  });

  test('the three faults the report found no longer read the same', () {
    final phone = profileGateFailureText(en, code: 'save_profile:invalid_phone');
    final line = profileGateFailureText(en, code: 'add_address:invalid_line');
    final missing = profileGateFailureText(en, code: 'save_profile:profile_missing');
    expect({phone, line, missing}.length, 3);
    // a refused phone is the same fault whether save_profile or add_address
    // said it, so the customer reads one sentence for it
    expect(profileGateFailureText(en, code: 'add_address:invalid_phone'), phone);
  });

  test('an unknown code falls back to the generic line', () {
    expect(profileGateFailureText(en, code: null), en.profileSaveFailed);
    expect(profileGateFailureText(en, code: 'save_profile:failed'), en.profileSaveFailed);
    expect(profileGateFailureText(en, code: 'add_address:failed'), en.profileSaveFailed);
  });

  test('the address half is told apart from the profile half', () {
    expect(profileGateFailureIsAddress('add_address:invalid_line'), isTrue);
    expect(profileGateFailureIsAddress('add_address:too_many'), isTrue);
    expect(profileGateFailureIsAddress('save_profile:invalid_phone'), isFalse);
    expect(profileGateFailureIsAddress('profile_status:failed'), isFalse);
    expect(profileGateFailureIsAddress(null), isFalse);
  });
}
