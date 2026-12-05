import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom-tab container: every tab stays mounted, like an [IndexedStack], so
/// each one keeps its state and its view model, and a switch cross-fades the
/// old tab out while the new one fades in instead of cutting.
///
/// A tab that is neither on screen nor fading is offstage, exactly as
/// [IndexedStack] keeps it: it takes no tap, no semantics, no layout and no
/// paint, and a widget test's finder does not see it.
class AppTabSwitcher extends StatefulWidget {
  const AppTabSwitcher({
    required this.index,
    required this.children,
    super.key,
  });

  /// The tab to show.
  final int index;

  /// One widget per tab, always in the same order.
  final List<Widget> children;

  @override
  State<AppTabSwitcher> createState() => _AppTabSwitcherState();
}

class _AppTabSwitcherState extends State<AppTabSwitcher>
    with SingleTickerProviderStateMixin {
  /// 1 when the switch is done, 0 while the new tab starts to appear.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1,
  );

  /// The tab fading out, while a switch is in flight.
  int? _outgoing;

  @override
  void didUpdateWidget(covariant AppTabSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    if (!AppMotion.on(context)) {
      _outgoing = null;
      return;
    }
    _outgoing = oldWidget.index;
    _controller.duration = AppMotion.tab;
    _controller.forward(from: 0).whenCompleteOrCancel(_fadeFinished);
  }

  void _fadeFinished() {
    if (!mounted || _outgoing == null) return;
    setState(() => _outgoing = null);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = _controller.drive(CurveTween(curve: AppMotion.enter));
    final leaving = ReverseAnimation(curved);
    return Stack(
      alignment: AlignmentDirectional.topStart,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          _layer(
            widget.children[i],
            active: i == widget.index,
            onStage: i == widget.index || i == _outgoing,
            opacity: i == widget.index
                ? curved
                : (i == _outgoing ? leaving : kAlwaysCompleteAnimation),
          ),
      ],
    );
  }

  /// One tab. The widget chain never changes shape, only its values, so a
  /// tab keeps its state when it goes off screen and comes back. A tab that
  /// is neither on screen nor fading is offstage: no layout, no paint, no
  /// taps, no semantics, and a test finder does not see it.
  Widget _layer(
    Widget child, {
    required bool active,
    required bool onStage,
    required Animation<double> opacity,
  }) {
    return Offstage(
      offstage: !onStage,
      child: IgnorePointer(
        ignoring: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: FadeTransition(
            opacity: opacity,
            child: TickerMode(enabled: active, child: child),
          ),
        ),
      ),
    );
  }
}
