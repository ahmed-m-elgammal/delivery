import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_spinner.dart';

/// The screen's one action, taken by a deliberate drag.
///
/// A tap is too easy to land on with a bag in the other hand, and the step it
/// takes tells the customer the food is moving. The thumb has to travel the
/// width of the bar before anything happens; let go early and it springs back
/// with nothing sent. The drag follows the text direction, so Arabic sweeps
/// right to left. A screen reader confirms it with one activation, because a
/// drag is not something it can perform.
class AppSwipeConfirm extends StatefulWidget {
  const AppSwipeConfirm({
    required this.label,
    required this.onConfirmed,
    this.busy = false,
    this.enabled = true,
    super.key,
  });

  /// Already-localized label (rule 2).
  final String label;

  /// Called once, when the thumb reaches the end.
  final VoidCallback onConfirmed;

  /// The step is being saved: the thumb goes back to the start and nothing
  /// moves until it clears.
  final bool busy;

  final bool enabled;

  @override
  State<AppSwipeConfirm> createState() => _AppSwipeConfirmState();
}

class _AppSwipeConfirmState extends State<AppSwipeConfirm>
    with SingleTickerProviderStateMixin {
  /// How far along the bar the thumb has to be for a release to count.
  static const double _pass = 0.85;

  late final AnimationController _snap = AnimationController(
    vsync: this,
    duration: AppMotion.tab,
  );

  /// How far the thumb has travelled from the start, in reading-direction
  /// pixels.
  double _offset = 0;
  double _from = 0;
  double _to = 0;
  double _travel = 0;
  bool _confirming = false;

  bool get _ready => widget.enabled && !widget.busy;

  @override
  void initState() {
    super.initState();
    _snap.addListener(_tick);
  }

  @override
  void didUpdateWidget(covariant AppSwipeConfirm old) {
    super.didUpdateWidget(old);
    if (widget.busy && !old.busy) {
      _snap.stop();
      _confirming = false;
      _from = 0;
      _to = 0;
      if (_offset != 0) setState(() => _offset = 0);
    }
  }

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  void _tick() {
    final t = Curves.easeOut.transform(_snap.value);
    setState(() => _offset = _from + (_to - _from) * t);
  }

  void _settleTo(double target) {
    _from = _offset;
    _to = target;
    _snap.forward(from: 0).whenComplete(() {
      if (!mounted || _snap.status != AnimationStatus.completed) return;
      if (_confirming) {
        _confirming = false;
        widget.onConfirmed();
      }
    });
  }

  void _onDrag(DragUpdateDetails details) {
    if (!_ready) return;
    _snap.stop();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final delta = rtl ? -details.delta.dx : details.delta.dx;
    setState(() => _offset = (_offset + delta).clamp(0.0, _travel));
  }

  void _onEnd(DragEndDetails details) {
    if (!_ready) return;
    if (_travel > 0 && _offset >= _travel * _pass) {
      _confirming = true;
      _settleTo(_travel);
    } else {
      _confirming = false;
      _settleTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = AppSize.primaryAction;
        final inset = AppSpacing.xs;
        final thumb = height - inset * 2;
        final travel = (constraints.maxWidth - thumb - inset * 2).clamp(
          0.0,
          double.infinity,
        );
        _travel = travel;
        final offset = _offset.clamp(0.0, travel);
        final progress = travel == 0 ? 0.0 : offset / travel;
        return Semantics(
          label: widget.label,
          button: true,
          enabled: _ready,
          // The one way a screen reader can take this step: it cannot drag.
          onTap: _ready ? widget.onConfirmed : null,
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: _onDrag,
              onHorizontalDragEnd: _onEnd,
              child: Container(
                height: height,
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(
                          start: thumb + inset * 2,
                          end: inset,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Opacity(
                                opacity: 1 - progress * 0.7,
                                child: Text(
                                  widget.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleSmall?.copyWith(
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            // The three faint arrows say which way the thumb
                            // goes; chevron_right_rounded mirrors in Arabic.
                            for (var i = 0; i < 3; i++)
                              Icon(
                                Icons.chevron_right_rounded,
                                size: AppIconSize.meta,
                                color: scheme.primary.withValues(
                                  alpha: 1 - progress,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: inset + offset,
                      top: inset,
                      bottom: inset,
                      child: Container(
                        width: thumb,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Center(
                          child: widget.busy
                              ? const AppSpinner(color: AppColors.onPrimary)
                              : Icon(
                                  Icons.chevron_right_rounded,
                                  size: AppIconSize.headerAction,
                                  color: scheme.onPrimary,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
