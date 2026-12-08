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
  const MapCredit({required this.text, required this.onOpen, super.key});

  final String text;
  final VoidCallback onOpen;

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
        margin: const EdgeInsets.all(AppSpacing.xs),
        padding: const EdgeInsets.all(AppSpacing.xs),
        color: AppColors.surface,
        child: Text.rich(
          TextSpan(text: widget.text, style: style, recognizer: _tap),
        ),
      ),
    );
  }
}
