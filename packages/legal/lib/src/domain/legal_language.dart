import 'dart:ui' show TextDirection;

/// A language the legal documents are published in. The switch label is
/// the language's own name, so it needs no translation.
enum LegalLanguage {
  en('en', 'EN', TextDirection.ltr),
  ar('ar', 'عربي', TextDirection.rtl);

  const LegalLanguage(this.code, this.nativeLabel, this.direction);

  /// Locale language code, also the asset file suffix.
  final String code;

  /// Label for the switch, in the language itself.
  final String nativeLabel;

  /// Reading direction of the document body.
  final TextDirection direction;

  /// The document language for an app language code; English otherwise.
  static LegalLanguage fromCode(String code) =>
      code == 'ar' ? LegalLanguage.ar : LegalLanguage.en;
}
