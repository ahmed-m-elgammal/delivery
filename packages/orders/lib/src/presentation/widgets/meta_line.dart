import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The order card's meta line: the shops, the items and how it is paid.
///
/// The separator cannot be made to behave with a non-breaking space: glued to
/// the word after it, it starts a line with a dot when the line runs out; glued
/// to the word before it, it ends one there. So the line is drawn whole while
/// it fits, and as plain segments with no separator at all when it does not.
/// Nothing can land at an edge, because a wrapped line never carries one.
class MetaLine extends StatelessWidget {
  const MetaLine({required this.text, this.style, super.key});

  /// The localized line, as the ARB builds it: segments joined by the middle
  /// dot, which is what [separator] finds in either language.
  final String text;

  final TextStyle? style;

  /// What the ARB puts between two segments, with the non-breaking space it
  /// carries in Arabic. Both edges are optional so one pattern reads both.
  static final RegExp separator = RegExp(r'\s*·\s*');

  @override
  Widget build(BuildContext context) {
    final segments = text.split(separator);
    if (segments.length < 2) return Text(text, style: style);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout(maxWidth: constraints.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.dispose();
        if (fits) return Text(text, style: style);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final segment in segments) Text(segment, style: style),
          ],
        );
      },
    );
  }
}
