/// The delivery estimate the server renders for a live order (Q-J,
/// `docs/rules-v1.md`): the vendor's preparation time plus travel time, shown
/// as "about X min".
///
/// Both sentences arrive from the server, already localized, and the screen
/// prints one of them. That is deliberate: the number and the words around it
/// are one decision (Q-J, 51996583), and a client that formatted the number
/// itself would be free to print "36 min" with the confidence of a routed
/// arrival time when all the server ever measured is a straight line at a fixed
/// speed (`0220`).
///
/// Absent is absent. When there is nothing to estimate - no `eta_speed_kmh`
/// setting, no pin on the address, no bag still moving - every field is null
/// and the tracking screen draws no row at all, rather than a zero, a dash or a
/// placeholder. An invented estimate is worse than no estimate.
class OrderEstimate {
  const OrderEstimate({this.minutes, this.en, this.ar});

  /// Nothing to estimate: the screen draws no line.
  static const none = OrderEstimate();

  /// The whole minutes the server worked out. The screen never prints this;
  /// it prints [en] or [ar], which the server rendered from the same number.
  final int? minutes;

  /// The estimate in English, as the server wrote it ("About 36 min").
  final String? en;

  /// The estimate in Arabic, as the server wrote it.
  final String? ar;

  /// True when the server had nothing to say, so there is no line to draw.
  bool get isEmpty => en == null && ar == null;

  /// What to print for [languageCode], or null when the server sent nothing for
  /// that language.
  String? inLanguage(String languageCode) => languageCode == 'ar' ? ar : en;

  /// Reads `order_estimate` (0220). Every field is optional on purpose: the
  /// function answers with nulls rather than with a guess.
  factory OrderEstimate.fromJson(Map<String, dynamic> json) => OrderEstimate(
    minutes: (json['minutes'] as num?)?.toInt(),
    en: _sentence(json['en']),
    ar: _sentence(json['ar']),
  );

  /// A rendered sentence, or null. A blank string is nothing said, so it does
  /// not become a row with no words in it.
  static String? _sentence(Object? value) {
    if (value is! String) return null;
    final text = value.trim();
    return text.isEmpty ? null : text;
  }
}
