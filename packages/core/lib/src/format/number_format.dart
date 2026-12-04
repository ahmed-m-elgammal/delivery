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

  /// Pre-formatted decimal text such as money amounts: keeps the caller's
  /// separators and precision.
  static String digitsOf(String formatted, String locale) => formatted;

  static String _digits(String text, String locale) => text;
}
