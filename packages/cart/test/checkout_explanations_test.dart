import 'package:cart/src/presentation/widgets/checkout_payment_step.dart';
import 'package:cart/src/presentation/profile_gate_failure_text.dart';
import 'package:cart/l10n/cart_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The gate saves the profile before it saves an address, so a signed-in
/// customer with no users row reaches it as `save_profile:profile_missing`, not
/// as an address code. That arm still said "Sign in again to save your details",
/// which is the sentence the last round was about, and it disagreed with the
/// address form's line for the same condition.
void main() {
  late CartLocalizations en;
  setUp(() async {
    en = await CartLocalizations.delegate.load(const Locale('en'));
  });

  test('a missing account row is named, not hidden behind "sign in again"', () {
    final text = profileGateFailureText(en, code: 'save_profile:profile_missing');

    expect(text, isNot(en.profileErrorSignInAgain));
    expect(text, 'Your account details are missing. Sign out and sign in again.');
  });

  test('a session that ended keeps the plain sign-in line', () {
    expect(
      profileGateFailureText(en, code: 'save_profile:not_signed_in'),
      en.profileErrorSignInAgain,
    );
  });

  test('a code field is not explained as "no price coming"', () {
    // the summary above already says why there is no price
    expect(promoNeedsPrice(hasPrice: false, refused: true), isFalse);
  });

  test('a slow first read does say why Apply is closed', () {
    expect(promoNeedsPrice(hasPrice: false, refused: false), isTrue);
  });

  test('a priced cart needs no explanation', () {
    expect(promoNeedsPrice(hasPrice: true, refused: false), isFalse);
  });
}
