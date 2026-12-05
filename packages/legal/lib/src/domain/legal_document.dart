/// The two bundled legal documents.
enum LegalDocument {
  terms('terms'),
  privacy('privacy');

  const LegalDocument(this.assetStem);

  /// File stem under assets/legal (a constant, never shown to users).
  final String assetStem;
}
