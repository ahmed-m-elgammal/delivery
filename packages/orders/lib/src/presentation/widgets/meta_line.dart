import 'package:material_ui/material_ui.dart';

/// The order card's meta line: the shops, the items and how it is paid.
///
/// The separator cannot be made to behave with a non-breaking space: glued to
/// the word after it, it starts a line with a dot when the line runs out; glued
/// to the word before it, it ends one there. So the line is drawn whole while
/// it fits, and as plain segments with no separator at all when it does not.
/// Nothing can land at an edge, because a wrapped line never carries one.
///
/// Two edges the first version left open, and this one closes:
/// - A parent that gives the line an unbounded width always "fits", which put
///   the plain line back with a separator free to reach an edge. An infinite
///   maxWidth now draws the segments instead, so the guarantee does not depend
///   on the caller.
/// - The stacked branch drew one `Text` per segment, so a screen reader read
///   three items instead of one line. The column is now a single semantics
///   node carrying the whole line.
class MetaLine extends StatelessWidget {
  const MetaLine({required this.text, this.style, this.separator, super.key});

  /// The localized line, as the ARB builds it: segments joined by the middle
  /// dot, which is what [separator] finds in either language.
  final String text;

  final TextStyle? style;

  /// What the ARB puts between two segments, with the non-breaking space it
  /// carries in Arabic. Both edges are optional so one pattern reads both.
  ///
  /// Overridable so a language whose ARB joins segments another way can pass
  /// its own pattern instead of silently losing the stacking.
  final RegExp? separator;

  /// The pattern the customer ARBs use.
  static final RegExp defaultSeparator = RegExp(r'\s*·\s*');

  @override
  Widget build(BuildContext context) {
    final segments = text.split(separator ?? defaultSeparator);
    if (segments.length < 2) return Text(text, style: style);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Nothing to measure against, and every layout "fits" against
        // infinity: stack, so the line cannot grow a separator at an edge.
        if (!constraints.maxWidth.isFinite) return _stacked(segments);
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout(maxWidth: constraints.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.dispose();
        if (fits) return Text(text, style: style);
        return _stacked(segments);
      },
    );
  }

  Widget _stacked(List<String> segments) => Semantics(
    label: segments.join(' '),
    child: ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final segment in segments) Text(segment, style: style),
        ],
      ),
    ),
  );
}
