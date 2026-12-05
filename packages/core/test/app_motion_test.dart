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
    expect(AppMotion.routeDuration(AppMotion.page), Duration.zero);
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
