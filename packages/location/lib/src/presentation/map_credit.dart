import 'package:core/core.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// The Open Database License credit.
///
/// It owns its tap recognizer rather than leaning on
/// SimpleAttributionLayer.singleLink, which allocates one inside its builder and
/// never disposes it: a recognizer leaked per rebuild was survivable while the
/// credit was a backup path, and is not now that it is the only way the credit
/// opens. Nothing may wrap this in a tap detector either, because the layer
/// fills the map and a detector around it swallows every tap on the map.
class MapCredit extends StatefulWidget {
  const MapCredit({
    required this.text,
    required this.onOpen,
    this.bottomInset = 0,
    super.key,
  });

  final String text;
  final VoidCallback onOpen;

  /// How far to lift the credit off the map's bottom edge, in logical pixels.
  ///
  /// A screen that puts its own panel over the bottom of the map passes that
  /// panel's height here: attribution has to be visible whenever the map is, so
  /// the credit moves up rather than being covered.
  final double bottomInset;

  @override
  State<MapCredit> createState() => _MapCreditState();
}

class _MapCreditState extends State<MapCredit> {
  late final TapGestureRecognizer _tap;

  @override
  void initState() {
    super.initState();
    _tap = TapGestureRecognizer()..onTap = widget.onOpen;
  }

  @override
  void didUpdateWidget(MapCredit old) {
    super.didUpdateWidget(old);
    if (old.onOpen != widget.onOpen) _tap.onTap = widget.onOpen;
  }

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: AppColors.textPrimary);
    return Align(
      alignment: Alignment.bottomRight,
      // a margin inside the map's own edge, so the box is not flush against the
      // frame and the last word cannot be clipped by it
      child: Container(
        margin: EdgeInsets.fromLTRB(
          AppSpacing.xs,
          AppSpacing.xs,
          AppSpacing.xs,
          AppSpacing.xs + widget.bottomInset,
        ),
        padding: const EdgeInsets.all(AppSpacing.xs),
        color: AppColors.surface,
        // The credit is a Latin string with the mark first. Inside an Arabic
        // paragraph the bidi algorithm moves that mark to the right end and the
        // licence reads backwards, so this text carries its own direction
        // rather than inheriting the screen's.
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Text.rich(
            TextSpan(text: widget.text, style: style, recognizer: _tap),
            textDirection: TextDirection.ltr,
          ),
        ),
      ),
    );
  }
}
