/// A phone number written with the digits the backend can store.
///
/// save_profile (0039:145-149) and add_address (0175:105-109) both strip
/// spaces, dashes and a plus and then require ASCII digits, so a number typed
/// or pasted with Arabic-Indic digits (٠-٩, U+0660-0669) or Extended
/// Arabic-Indic digits (۰-۹, U+06F0-06F9) is refused as `invalid_phone`
/// forever: the customer cannot see that the digit shapes are the problem.
/// This rewrites those digits as ASCII and leaves every other character
/// alone, so the server still judges the number and still refuses one that is
/// genuinely invalid. It removes a spelling, never a refusal.
String normalizedPhoneDigits(String value) {
  final out = StringBuffer();
  for (final rune in value.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      out.writeCharCode(0x30 + (rune - 0x0660));
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      out.writeCharCode(0x30 + (rune - 0x06F0));
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}
