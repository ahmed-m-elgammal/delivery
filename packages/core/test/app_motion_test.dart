import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Motion tokens (tasks 5.21): the values live in one place and everything
/// switches off for a reduced-motion user and for tests.
void main() {
  tearDown(AppMotion.turnOnForTests);

  test('the press, page and splash tokens are set', () {
    expect(AppMotion.pressScale, 0.97);
    expect(AppMotion.pressSlop, greaterThan(0));
    expect(AppMotion.press, const Duration(milliseconds: 90));
    expect(
      AppMotion.tab.inMilliseconds,
      lessThan(AppMotion.page.inMilliseconds),
    );
    expect(AppMotion.splashFade.inMilliseconds, greaterThan(0));
    expect(AppMotion.pageSlide, greaterThan(0));
  });

  test('the Wave 2 tracking and carousel tokens are set', () {
    // a pulse is a slow breath, not a blink: longer than any one transition
    expect(
      AppMotion.stepPulse.inMilliseconds,
      greaterThan(AppMotion.page.inMilliseconds),
    );
    expect(AppMotion.stepPulseScale, greaterThan(1));
    // the headline swap is a fade between two existing transitions
    expect(
      AppMotion.statusCrossFade.inMilliseconds,
      greaterThan(AppMotion.tab.inMilliseconds),
    );
    expect(
      AppMotion.statusCrossFade.inMilliseconds,
      lessThan(AppMotion.page.inMilliseconds),
    );
    expect(AppMotion.connectorGrow.inMilliseconds, greaterThan(0));
    // a card has to be readable before the carousel moves on
    expect(
      AppMotion.carouselAdvance.inMilliseconds,
      greaterThan(AppMotion.connectorGrow.inMilliseconds),
    );
    expect(AppMotion.carouselPauseOnTouch, isTrue);
  });

  test('route durations follow the test switch', () {
    final route = AppPageRoute<void>(builder: (_) => const SizedBox());
    expect(route.transitionDuration, AppMotion.page);
    expect(route.reverseTransitionDuration, AppMotion.page);

    final fade = AppPageRoute<void>(
      builder: (_) => const SizedBox(),
      transition: AppRouteTransition.fade,
    );
    expect(fade.transitionDuration, AppMotion.splashFade);

    AppMotion.turnOffForTests();
    expect(AppMotion.offForTests, isTrue);
    expect(AppMotion.forRoute(AppMotion.page), Duration.zero);
  });

  testWidgets('resolve keeps the duration, and drops it when motion is off', (
    tester,
  ) async {
    late Duration withMotion;
    late Duration withoutMotion;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            withMotion = AppMotion.resolve(context, AppMotion.tab);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(withMotion, AppMotion.tab);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              withoutMotion = AppMotion.resolve(context, AppMotion.tab);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(withoutMotion, Duration.zero);
  });
}
