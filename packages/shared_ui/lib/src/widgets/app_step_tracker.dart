import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The steps of one job as markers with their words under them.
///
/// Colour is never the only signal: a step already behind carries a check, the
/// step in hand carries a dot, and a step still ahead is a plain ring, so the
/// row reads with the sound off and in greyscale. The row follows the text
/// direction, so Arabic runs right to left with no `left`/`right` anywhere
/// (rule 2).
class AppStepTracker extends StatelessWidget {
  const AppStepTracker({
    required this.steps,
    required this.done,
    required this.active,
    this.reachable,
    this.onStepTap,
    super.key,
  });

  /// Already-localized step labels, in order (rule 2).
  final List<String> steps;

  /// How many steps are behind, 0 to [steps].length.
  final int done;

  /// The step in hand; clamped to the last one, so a finished job highlights
  /// its last step instead of running off the end.
  final int active;

  /// Steps that may be tapped, 0-based. Null is the read-only row the order
  /// tracking screen draws: with no [onStepTap] and no [reachable] this widget
  /// behaves exactly as it did before either existed.
  final Set<int>? reachable;

  /// Called with the step's index when a reachable step is tapped.
  final ValueChanged<int>? onStepTap;

  bool _tappable(int i) =>
      onStepTap != null && (reachable?.contains(i) ?? false) && i != active;

  /// The marker's side, and the share of the row each step and each gap gets.
  /// Labels need more room than the line between them, so a step is wider.
  static const double _marker = AppIconSize.step;
  static const int _stepFlex = 3;
  static const int _gapFlex = 2;

  bool _done(int i) => i < done;

  Widget _markerFor(BuildContext context, int i) {
    final scheme = Theme.of(context).colorScheme;
    if (_done(i)) {
      return Container(
        width: _marker,
        height: _marker,
        decoration: BoxDecoration(
          color: scheme.primary,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.check_rounded,
          size: _marker * 0.6,
          color: scheme.onPrimary,
        ),
      );
    }
    final here = i == active.clamp(0, steps.length - 1);
    return Container(
      width: _marker,
      height: _marker,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: here ? scheme.primary : scheme.outlineVariant,
          width: AppSize.hairline * 2,
        ),
      ),
      child: here
          ? Container(
              width: _marker * 0.4,
              height: _marker * 0.4,
              decoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }

  TextStyle? _labelStyle(BuildContext context, int i) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final here = i == active.clamp(0, steps.length - 1);
    if (here) {
      return text.bodySmall?.copyWith(
        color: scheme.primary,
        fontWeight: AppFontWeights.emphasis,
      );
    }
    return text.bodySmall?.copyWith(
      color: _done(i) ? scheme.onSurface : scheme.onSurfaceVariant,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final last = steps.length - 1;
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i <= last; i++) ...[
              if (i > 0)
                Expanded(
                  flex: _gapFlex,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    child: Container(
                      height: AppSize.hairline,
                      color: _done(i) ? scheme.primary : scheme.outlineVariant,
                    ),
                  ),
                ),
              Expanded(
                flex: _stepFlex,
                child: _tappable(i)
                    ? Semantics(
                        button: true,
                        label: steps[i],
                        child: InkWell(
                          onTap: () => onStepTap!(i),
                          customBorder: const CircleBorder(),
                          child: Center(child: _markerFor(context, i)),
                        ),
                      )
                    : Center(child: _markerFor(context, i)),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        // The labels sit in the same slot pattern as the markers above them,
        // so each word stays under its own circle in both directions.
        LayoutBuilder(
          builder: (context, constraints) {
            // The share of the row one label gets, which is the width a word
            // has to fit into.
            final flexes = last * (_stepFlex + _gapFlex) + _stepFlex;
            final cell = constraints.maxWidth * _stepFlex / flexes;
            return _labels(context, last, cell);
          },
        ),
      ],
    );
  }

  /// The words, one per step, each under its own marker.
  Widget _labels(BuildContext context, int last, double cell) {
    return Row(
      children: [
        for (var i = 0; i <= last; i++) ...[
          if (i > 0) const Expanded(flex: _gapFlex, child: SizedBox()),
          Expanded(
            flex: _stepFlex,
            child: _tappable(i)
                ? InkWell(
                    onTap: () => onStepTap!(i),
                    child: _label(context, i, cell),
                  )
                : _label(context, i, cell),
          ),
        ],
      ],
    );
  }

  /// One label, wrapped at its words and never inside one.
  ///
  /// A word longer than its own column - "restaurant" at 320 points and text
  /// scale 1.3 - used to be cut in half ("To resta / urant"), because a Text
  /// that cannot fit a word breaks it. The label now wraps to as many as three
  /// lines and, only when a single word is still wider than the column, caps
  /// the text scale just enough for that word: every word stays whole, the
  /// words stay under their own circle, and the size only shrinks on the
  /// narrowest phone at the largest scale.
  Widget _label(BuildContext context, int i, double cell) {
    final style = _labelStyle(context, i);
    final scaler = MediaQuery.textScalerOf(context);
    var longest = 0.0;
    for (final word in steps[i].split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      if (painter.width > longest) longest = painter.width;
    }
    final cap = longest <= cell || longest == 0 ? 1.0 : cell / longest;
    return Text(
      steps[i],
      textAlign: TextAlign.center,
      maxLines: 3,
      textScaler: scaler.clamp(maxScaleFactor: cap),
      style: style,
    );
  }
}
