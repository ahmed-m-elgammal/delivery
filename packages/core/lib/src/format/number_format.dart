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

  /// Pre-formatted text such as a money amount or a localized date: keeps the
  /// caller's separators and precision, and turns Arabic-Indic digits into
  /// Western ones.
  ///
  /// This is not a no-op, and it used to be one. `intl` formats Arabic with
  /// the digits its locale asks for, so a date came out as "٥ ديسمبر" - where
  /// ٥ and ٠ are one dot apart at phone size, and a rider reads the fifth of
  /// the month as the tenth. Western digits in both languages is Ali's rule
  /// (4 Dec); applying it here is what makes a formatter that builds its
  /// string from `intl` come out right, instead of every screen remembering.
  static String digitsOf(String formatted, String locale) {
    if (formatted.isEmpty) return formatted;
    return formatted.replaceAllMapped(_arabicIndic, (match) {
      final code = match.group(0)!.codeUnitAt(0);
      final zero = code >= _extendedArabicZero
          ? _extendedArabicZero
          : _arabicZero;
      return String.fromCharCode(_westernZero + (code - zero));
    });
  }

  /// A distance in metres as the cards print it: one decimal of a kilometre
  /// ("1.2"), which is the precision the vendor map already shows. The unit
  /// word is the caller's localized one and is never part of this string.
  static String kilometres(double meters, String locale) =>
      digitsOf((meters / 1000).toStringAsFixed(1), locale);

  /// A distance under a kilometre, in whole metres ("800"). The unit word is
  /// the caller's localized one and is never part of this string.
  ///
  /// The kilometre formatter below prints "0.0" for anything under fifty
  /// metres, and a card that says "0.0 km" reads as a value that failed to
  /// load rather than as a shop across the street.
  static String metres(double meters, String locale) =>
      digitsOf(meters.round().toString(), locale);

  /// The order's own code, the one string every side prints: "MK-" and the
  /// server's stored order number (`orders.order_no`) padded to six digits, and
  /// to its own length once it is longer (0134, Ali 71719460).
  ///
  /// The number is the server's; this only prints it. `order_code()` in the
  /// database is the same rule, which is why the customer, the shop, the rider
  /// and support all read one code instead of three.
  static String orderCode(int orderNo) =>
      'MK-${orderNo.toString().padLeft(6, '0')}';

  /// The code an order had before 0134: "MK-" and the first six hex characters
  /// of its id, which is `order_code_legacy()`'s body.
  ///
  /// Only for a row the server sent no order number for - a backend older than
  /// 0134, or a fixture. It is this shape and not the uuid's own first block
  /// because the admin code search still matches it (0134); a uuid prefix
  /// matched nothing, so a customer reading it out could not be found.
  static String legacyOrderCode(String orderId) {
    final hex = orderId.replaceAll('-', '');
    final head = hex.length > 6 ? hex.substring(0, 6) : hex;
    return 'MK-${head.toUpperCase()}';
  }

  static String _digits(String text, String locale) => digitsOf(text, locale);
}

/// Arabic-Indic (U+0660-U+0669) and Extended Arabic-Indic (U+06F0-U+06F9)
/// digits. Both ranges run in order, so each digit's Western value is its
/// distance from its own range's zero.
final _arabicIndic = RegExp('[\u0660-\u0669\u06F0-\u06F9]');

const _arabicZero = 0x0660;
const _extendedArabicZero = 0x06F0;
const _westernZero = 0x30;
