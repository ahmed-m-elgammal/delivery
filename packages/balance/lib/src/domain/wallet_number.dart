/// The wallet number the money goes to, checked before the request leaves the
/// phone.
///
/// An Egyptian mobile number is eleven digits starting 010, 011, 012 or 015.
/// The database refuses the same shape (0298, 0305), but a customer who typed
/// ten digits should be told on the phone rather than after a round trip that
/// tells him nothing he can act on.
library;

final RegExp _walletNumber = RegExp(r'^01[0125][0-9]{8}$');

/// The number to send to, or null when [input] is not a wallet number.
///
/// Arabic-Indic digits are the same number as Western ones (٠١٠ is 010), and
/// the spaces and dashes a person puts between groups are dropped, so a pasted
/// "010 1234 5678" is accepted rather than refused for its punctuation.
String? walletNumberOf(String input) {
  final digits = _digitsOf(input);
  return _walletNumber.hasMatch(digits) ? digits : null;
}

String _digitsOf(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      // Arabic-Indic
      buffer.writeCharCode(rune - 0x0660 + 0x30);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      // Eastern Arabic-Indic, as a Persian keyboard produces
      buffer.writeCharCode(rune - 0x06F0 + 0x30);
    } else if (rune >= 0x30 && rune <= 0x39) {
      buffer.writeCharCode(rune);
    } else if (rune == 0x20 || rune == 0x2D) {
      // a space or a dash between groups: not a digit, not a mistake
      continue;
    } else {
      // a letter, a plus, a parenthesis: not a number at all
      return '';
    }
  }
  return buffer.toString();
}
