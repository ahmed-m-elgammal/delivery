import 'package:material_ui/material_ui.dart';

/// Motion tokens (AGENTS.md rule 2): every duration, curve and press value
/// comes from here, never from a widget. The numbers mirror the `motion`
/// section of docs/design/tokens.json.
abstract final class AppMotion {
  /// A tappable shrinks to [pressScale] while a finger is down.
  static const Duration press = Duration(milliseconds: 90);
  static const Curve pressCurve = Curves.easeOut;
  static const double pressScale = 0.97;

  /// How far a finger may travel before a press counts as a scroll, in
  /// logical pixels (Flutter's own touch slop).
  static const double pressSlop = 18;

  /// A pushed screen fades in while it rises by [pageSlide].
  static const Duration page = Duration(milliseconds: 280);

  /// Rise of an incoming screen, as a fraction of its height.
  static const double pageSlide = 0.02;

  /// The splash handing off to the first screen: a pure fade.
  static const Duration splashFade = Duration(milliseconds: 400);

  /// One skeleton sweep crossing a loading placeholder.
  static const Duration shimmer = Duration(milliseconds: 1100);

  /// How long a load may run before a skeleton is worth showing. A shorter
  /// load shows nothing, because a placeholder that flashes reads as a glitch.
  static const Duration skeletonDelay = Duration(milliseconds: 150);

  /// Once a skeleton is on screen it stays this long, so it settles instead
  /// of blinking out when the data lands just after it appeared.
  static const Duration skeletonMinimum = Duration(milliseconds: 400);

  /// A bottom tab switch: the incoming tab cross-fades in.
  static const Duration tab = Duration(milliseconds: 180);

  /// A count going up on a badge: the control bumps once so the change is
  /// seen even when the eye is on the product, not the corner.
  static const Duration badgePop = Duration(milliseconds: 260);
  static const double badgePopScale = 1.12;

  /// The bottom cart bar arriving when the first item is added.
  static const Duration cartBar = Duration(milliseconds: 240);

  /// A quantity number changing in the stepper: the new number pops in.
  static const Duration valueMorph = Duration(milliseconds: 180);

  /// The step the order is on in a tracking timeline: a ring pulses out from
  /// the active dot once per cycle, so the eye finds it without reading.
  static const Duration stepPulse = Duration(milliseconds: 1400);
  static const double stepPulseScale = 1.35;

  /// The order status headline changing: the old line fades out while the new
  /// one fades in, in the same place, so the screen does not jump.
  static const Duration statusCrossFade = Duration(milliseconds: 220);

  /// The timeline connector drawing from a reached step to the next one.
  static const Duration connectorGrow = Duration(milliseconds: 320);

  /// A promo card in the home carousel staying put before the next one slides
  /// in. Long enough to read the card, short enough to see there are more.
  static const Duration carouselAdvance = Duration(milliseconds: 5000);

  /// A finger on the carousel holds the advance: the next card waits until the
  /// finger is up, so a customer reading a card is never cut off mid-read.
  static const bool carouselPauseOnTouch = true;

  /// The row's add button handing over to the quantity stepper: the button
  /// shrinks away while the stepper grows in from the row's end.
  static const Duration addMorph = Duration(milliseconds: 200);

  /// [enter] for something arriving, [exit] for something leaving.
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;

  /// The menu section pill sliding from one chip to the next.
  static const Duration chipPill = Duration(milliseconds: 220);

  /// How much the vendor cover grows (as a fraction) by the time the first
  /// screen of scrolling is done.
  static const double coverZoom = 0.08;

  /// A cart badge count arriving: the number scales up from this
  /// fraction of its size instead of appearing at full size.
  static const double countPop = 0.8;

  static bool _offForTests = false;

  /// True while tests and previews run with motion off.
  static bool get offForTests => _offForTests;

  /// Switches motion off for this process: previews, goldens and widget
  /// tests that must not wait on an animation. Call [turnOnForTests] when
  /// done, so one test cannot leak the setting into the next.
  static void turnOffForTests() => _offForTests = true;

  static void turnOnForTests() => _offForTests = false;

  /// Whether motion may play: off for a reduced-motion user
  /// (MediaQuery.disableAnimations) and off while the test switch is set.
  static bool on(BuildContext context) =>
      !_offForTests &&
      !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);

  /// [duration], or nothing at all when motion is off.
  static Duration resolve(BuildContext context, Duration duration) =>
      on(context) ? duration : Duration.zero;

  /// For a route, whose timings are fixed when it is created and cannot
  /// read a context: only the test switch shortens them. [on] still drops
  /// the transition itself for a reduced-motion user.
  static Duration forRoute(Duration timing) =>
      _offForTests ? Duration.zero : timing;
}
