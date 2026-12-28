/// A phone number written the way the backend stores it.
///
/// save_profile (0039:145-149) and add_address (0175:105-109) both strip
/// spaces, dashes and a plus and then require ASCII digits, so a number typed
/// or pasted with Arabic-Indic digits (٠-٩, U+0660-0669), Extended
/// Arabic-Indic digits (۰-۹, U+06F0-06F9) or full-width digits (０-９,
/// U+FF10-FF19) is refused as `invalid_phone` forever: the customer cannot see
/// that the digit shapes are the problem.
///
/// [normalizedPhoneDigits] rewrites those digits as ASCII and leaves every
/// other character alone. It removes a spelling, never a refusal: the server
/// still judges the number.
String normalizedPhoneDigits(String value) {
  final out = StringBuffer();
  for (final rune in value.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      out.writeCharCode(0x30 + (rune - 0x0660));
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      out.writeCharCode(0x30 + (rune - 0x06F0));
    } else if (rune >= 0xFF10 && rune <= 0xFF19) {
      out.writeCharCode(0x30 + (rune - 0xFF10));
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}

/// True when the backend would accept [value] as a phone number.
///
/// The same test save_profile (0039:145-149) and add_address (0175:105-109)
/// apply: at least 7 and at most 15 ASCII digits once spaces, dashes and a
/// plus are gone. A screen uses it to know whether the number it is about to
/// send is the one the server will refuse, so it can ask for the field instead
/// of sending a number it knows is refused. It is a mirror of the server's
/// rule, so a change there has to come here too.
bool isSendablePhone(String value) {
  final digits = normalizedPhoneDigits(value).replaceAll(RegExp(r'[\s\-+]'), '');
  return digits.length >= 7 &&
      digits.length <= 15 &&
      RegExp(r'^[0-9]+$').hasMatch(digits);
}
