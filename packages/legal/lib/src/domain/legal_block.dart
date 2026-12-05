/// What a block of a legal document is.
enum LegalBlockKind { title, meta, heading, bullet, paragraph }

/// One block of a parsed legal document.
class LegalBlock {
  const LegalBlock(this.kind, this.text);

  final LegalBlockKind kind;
  final String text;
}
