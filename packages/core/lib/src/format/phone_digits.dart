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

/// The whitespace the backend's own `\s` matches - ASCII only. Dart's `\s`
/// also matches the non-breaking and ideographic spaces below, so a number
/// pasted with one of them passes a check written with `\s` and is then
/// refused by the server.
final _asciiSpaceAndDash = RegExp(r'[ \t\n\r\f\v\-+]');
final _dartOnlySpace = RegExp(
  '[\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]',
);

/// The number as the backend will receive it: the digits rewritten as ASCII,
/// and the whitespace it does not recognise removed.
///
/// Without this a value can pass [isSendablePhone] and still be refused: a
/// non-breaking space is whitespace to Dart and a character to the server.
String phoneForServer(String value) =>
    normalizedPhoneDigits(value).replaceAll(_dartOnlySpace, '');

/// True when the backend would accept [value] as a phone number.
///
/// The same test save_profile (0039:145-149) and add_address (0175:105-109)
/// apply: at least 7 and at most 15 ASCII digits once spaces, dashes and a
/// plus are gone. A screen uses it to know whether the number it is about to
/// send is the one the server will refuse, so it can ask for the field instead
/// of sending a number it knows is refused. It is a mirror of the server's
/// rule, so a change there has to come here too.
bool isSendablePhone(String value) {
  final digits = phoneForServer(value).replaceAll(_asciiSpaceAndDash, '');
  return digits.length >= 7 &&
      digits.length <= 15 &&
      RegExp(r'^[0-9]+$').hasMatch(digits);
}
