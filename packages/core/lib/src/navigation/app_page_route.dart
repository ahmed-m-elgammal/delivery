import 'package:material_ui/material_ui.dart';

import '../theme/app_motion.dart';

/// How an [AppPageRoute] brings the next screen in.
enum AppRouteTransition {
  /// Fade in while rising a hair: every normal push.
  slideFade,

  /// Fade only, no movement: the splash handing off to the first screen.
  fade,
}

/// The app's one page route (AGENTS.md rule 2): the transition, its duration
/// and its curve come from [AppMotion], so every push feels the same and
/// motion switches off in one place for reduced-motion users and for tests.
///
/// A normal push on iOS and macOS keeps the platform transition, because the
/// edge swipe back lives there; everywhere else the brand fade and rise plays.
class AppPageRoute<T> extends MaterialPageRoute<T> {
  AppPageRoute({
    required super.builder,
    super.settings,
    this.transition = AppRouteTransition.slideFade,
  });

  final AppRouteTransition transition;

  Duration get _duration => transition == AppRouteTransition.fade
      ? AppMotion.splashFade
      : AppMotion.page;

  @override
  Duration get transitionDuration => AppMotion.routeDuration(_duration);

  @override
  Duration get reverseTransitionDuration => AppMotion.routeDuration(_duration);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final platform = Theme.of(context).platform;
    final keepsPlatformTransition =
        transition == AppRouteTransition.slideFade &&
        (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS);
    if (!AppMotion.on(context) || keepsPlatformTransition) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    final curved = animation.drive(CurveTween(curve: AppMotion.enter));
    final faded = FadeTransition(opacity: curved, child: child);
    if (transition == AppRouteTransition.fade) return faded;
    return SlideTransition(
      position: curved.drive(
        Tween<Offset>(
          begin: const Offset(0, AppMotion.pageSlide),
          end: Offset.zero,
        ),
      ),
      child: faded,
    );
  }
}
