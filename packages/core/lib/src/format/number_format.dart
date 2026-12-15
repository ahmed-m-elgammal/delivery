/// Shared number formatting (AGENTS.md rule 2): widgets never stringify
/// numbers themselves. Digits are Western 0-9 in both languages (Ali, 4 Dec):
/// Arabic text stays Arabic, but a price reads the same in Cairo and in
/// English, and the Arabic-Indic ٥ is easy to misread as ٠ at phone size.
abstract final class AppNumberFormat {
  /// Integer counts (quantities, badge counts). [locale] is kept because every
  /// call site has it and because a locale-dependent rule would live here; it
  /// does not change the digits today.
  static String integer(int value, String locale) {
    return _digits(value.toString(), locale);
  }

  /// Money amount in EGP from integer piasters. The repo money rule
  /// (AGENTS.md, rules-v1, schema-v1) is integer piasters, never floats;
  /// this is the one shared piasters-to-amount formatter and its output
  /// is what feeds PriceLabel. Whole pounds render without decimals,
  /// otherwise two. Western digits in both languages (Ali, 4 Dec).
  static String egpFromPiasters(int piasters, String locale) {
    final sign = piasters < 0 ? '-' : '';
    final abs = piasters.abs();
    final pounds = abs ~/ 100;
    final remainder = abs % 100;
    final text = remainder == 0
        ? '$sign$pounds'
        : '$sign$pounds.${remainder.toString().padLeft(2, '0')}';
    return digitsOf(text, locale);
  }

  /// Pre-formatted decimal text such as money amounts or a clock time: keeps
  /// the caller's separators, precision and AM/PM marker, and rewrites the
  /// digits to Western. `DateFormat.jm('ar')` hands back «٧:١٢ م», which is the
  /// Arabic-Indic pair this exists to flatten, so a line that mixes a time with
  /// money cannot mix digit styles (Ali, 4 Dec).
  static String digitsOf(String formatted, String locale) =>
      _digits(formatted, locale);

  static const _arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  static const _extendedArabicIndic = '۰۱۲۳۴۵۶۷۸۹';

  static String _digits(String text, String locale) {
    if (!text.runes.any(_isEasternDigit)) return text;
    final out = StringBuffer();
    for (final rune in text.runes) {
      final i = _arabicIndic.indexOf(String.fromCharCode(rune));
      if (i >= 0) {
        out.write(i);
        continue;
      }
      final j = _extendedArabicIndic.indexOf(String.fromCharCode(rune));
      out.write(j >= 0 ? j : String.fromCharCode(rune));
    }
    return out.toString();
  }

  static bool _isEasternDigit(int rune) =>
      (rune >= 0x0660 && rune <= 0x0669) || (rune >= 0x06F0 && rune <= 0x06F9);
}
