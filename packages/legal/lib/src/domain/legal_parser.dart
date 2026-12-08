import 'legal_block.dart';

/// Parses the bundled legal markdown: `# title`, `## heading`, `- bullet`,
/// and plain paragraphs. The paragraph right after the title is the
/// "last updated" line and becomes [LegalBlockKind.meta]. Text is kept
/// exactly as published.
List<LegalBlock> parseLegal(String source) {
  final blocks = <LegalBlock>[];
  var sawTitle = false;
  var sawMeta = false;
  for (final raw in source.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('## ')) {
      blocks.add(LegalBlock(LegalBlockKind.heading, line.substring(3)));
    } else if (line.startsWith('# ')) {
      sawTitle = true;
      blocks.add(LegalBlock(LegalBlockKind.title, line.substring(2)));
    } else if (line.startsWith('- ')) {
      blocks.add(LegalBlock(LegalBlockKind.bullet, line.substring(2)));
    } else if (sawTitle && !sawMeta) {
      sawMeta = true;
      blocks.add(LegalBlock(LegalBlockKind.meta, line));
    } else {
      blocks.add(LegalBlock(LegalBlockKind.paragraph, line));
    }
  }
  return blocks;
}
