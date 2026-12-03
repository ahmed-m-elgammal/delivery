/// Shared number formatting (AGENTS.md rule 2): widgets never stringify
/// numbers themselves. Arabic locales get Arabic-Indic digits.
abstract final class AppNumberFormat {
  static const _arabicDigits = [
    '\u0660',
    '\u0661',
    '\u0662',
    '\u0663',
    '\u0664',
    '\u0665',
    '\u0666',
    '\u0667',
    '\u0668',
    '\u0669',
  ];

  /// Integer counts (quantities, badge counts).
  static String integer(int value, String locale) {
    return _digits(value.toString(), locale);
  }

  /// Money amount in EGP from integer piasters. The repo money rule
  /// (AGENTS.md, rules-v1, schema-v1) is integer piasters, never floats;
  /// this is the one shared piasters-to-amount formatter and its output
  /// is what feeds PriceLabel. Whole pounds render without decimals,
  /// otherwise two; Arabic locales get Arabic-Indic digits.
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

  /// Pre-formatted decimal text such as money amounts: converts digits only,
  /// keeping the caller's separators and precision.
  static String digitsOf(String formatted, String locale) {
    return _digits(formatted, locale);
  }

  static String _digits(String text, String locale) {
    if (!locale.startsWith('ar')) return text;
    return text.split('').map((c) {
      final code = c.codeUnitAt(0);
      if (code >= 0x30 && code <= 0x39) return _arabicDigits[code - 0x30];
      return c;
    }).join();
  }
}
