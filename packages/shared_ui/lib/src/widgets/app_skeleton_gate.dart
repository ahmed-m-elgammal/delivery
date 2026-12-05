import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Holds a loading skeleton back until loading has lasted [delay], then keeps
/// it on screen for at least [minimum] once it appears.
///
/// A skeleton that shows for a few frames is worse than no skeleton: it
/// flashes and reads as a glitch. So a load that finishes inside [delay] shows
/// nothing at all, and a load slow enough to show a skeleton keeps it long
/// enough to settle rather than blinking out when the data lands.
///
/// Both timings go through [AppMotion.resolve], so with motion off (a
/// reduced-motion user, previews and tests) they are zero and the gate is a
/// pass-through: the skeleton shows exactly while loading and the content
/// appears the moment it is ready, which is what every screen did before this
/// existed. Nothing here moves, so a reduced-motion user loses no placeholder;
/// what they lose is the wait, which only exists to smooth a transition they
/// asked not to see.
///
/// The content is built through [builder] only when it is the thing on screen,
/// so a screen whose data is still null never has to build against a null.
class AppSkeletonGate extends StatefulWidget {
  const AppSkeletonGate({
    required this.loading,
    required this.skeleton,
    required this.builder,
    this.delay = AppMotion.skeletonDelay,
    this.minimum = AppMotion.skeletonMinimum,
    super.key,
  });

  /// Whether the screen is still waiting for its first content.
  final bool loading;

  /// Shown in place of the content once [delay] has passed.
  final Widget skeleton;

  /// The loaded screen, built only when it is shown.
  final WidgetBuilder builder;

  /// How long a load may run before the skeleton is worth showing.
  final Duration delay;

  /// How long the skeleton stays once it has appeared.
  final Duration minimum;

  @override
  State<AppSkeletonGate> createState() => _AppSkeletonGateState();
}

class _AppSkeletonGateState extends State<AppSkeletonGate> {
  bool _showing = false;
  bool _minimumElapsed = false;
  bool _hidePending = false;
  bool _armed = false;
  Timer? _delay;
  Timer? _minimum;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the timings are read through the context, so the first arm waits until
    // there is one
    if (_armed) return;
    _armed = true;
    if (widget.loading) _startDelay();
  }

  @override
  void didUpdateWidget(AppSkeletonGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading == oldWidget.loading) return;
    if (widget.loading) {
      // a refresh while the skeleton is up keeps it up: no blink between the
      // first load and the next one
      _hidePending = false;
      if (_showing) {
        _startMinimum();
      } else {
        _startDelay();
      }
      return;
    }
    if (_showing) {
      _hidePending = true;
      if (_minimumElapsed) _hide();
    } else {
      // finished inside the delay: the skeleton never appeared, so nothing
      // flashes and the content shows on this frame
      _cancel(_delay);
      _delay = null;
    }
  }

  void _startDelay() {
    _cancel(_delay);
    _delay = null;
    final delay = AppMotion.resolve(context, widget.delay);
    if (delay == Duration.zero) {
      // motion off: no wait to smooth, so the skeleton is simply the loading
      // state, as it was before this gate existed
      _show();
      return;
    }
    _delay = Timer(delay, _show);
  }

  void _show() {
    _delay = null;
    if (!mounted || _showing) return;
    setState(() {
      _showing = true;
      _minimumElapsed = false;
    });
    _startMinimum();
  }

  void _startMinimum() {
    _cancel(_minimum);
    _minimum = null;
    final minimum = AppMotion.resolve(context, widget.minimum);
    if (minimum == Duration.zero) {
      _minimumElapsed = true;
      if (_hidePending) _hide();
      return;
    }
    _minimumElapsed = false;
    _minimum = Timer(minimum, () {
      _minimum = null;
      _minimumElapsed = true;
      if (_hidePending) _hide();
    });
  }

  void _hide() {
    if (!mounted) return;
    setState(() {
      _showing = false;
      _hidePending = false;
    });
  }

  void _cancel(Timer? timer) => timer?.cancel();

  @override
  void dispose() {
    _cancel(_delay);
    _cancel(_minimum);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showing) return widget.skeleton;
    // still inside the delay: nothing on screen yet, rather than a flash
    if (widget.loading) return const SizedBox.shrink();
    return widget.builder(context);
  }
}
