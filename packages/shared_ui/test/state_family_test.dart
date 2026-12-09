import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The three state screens are one family: the same slot for the accent, the
/// same title, the same optional second line, on the same rhythm.
///
/// The loading state is the one that was missing, and its absence is what made
/// a slow screen look like a broken one: a bare spinner on an empty field says
/// that something is happening and nothing else, and it cannot be told from a
/// screen that never painted.
void main() {
  setUpAll(loadBrandFonts);
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  testWidgets('the loading state says what it is waiting for', (tester) async {
    await tester.pumpWidget(
      brandScene(
        const [
          AppLoadingState(
            title: 'Loading the map...',
            message: 'This usually takes a few seconds.',
          ),
        ],
        direction: TextDirection.ltr,
      ),
    );
    expect(find.text('Loading the map...'), findsOneWidget);
    expect(find.text('This usually takes a few seconds.'), findsOneWidget);
    expect(find.byType(AppSpinner), findsOneWidget);
  });

  testWidgets('the loading state reads right to left too', (tester) async {
    await tester.pumpWidget(
      brandScene(
        const [AppLoadingState(title: 'جارٍ تحميل الخريطة...')],
        direction: TextDirection.rtl,
      ),
    );
    expect(find.text('جارٍ تحميل الخريطة...'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(AppLoadingState))),
      TextDirection.rtl,
    );
  });

  testWidgets('an error state can say why, under what happened', (
    tester,
  ) async {
    var retried = 0;
    await tester.pumpWidget(
      brandScene(
        [
          AppErrorState(
            message: "The map didn't load.",
            detail: "That's usually a connection problem.",
            retryLabel: 'Try again',
            onRetry: () => retried++,
          ),
        ],
        direction: TextDirection.ltr,
      ),
    );
    expect(find.text("The map didn't load."), findsOneWidget);
    expect(find.text("That's usually a connection problem."), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
  });

  testWidgets('an error state with no detail is the one line it always was', (
    tester,
  ) async {
    await tester.pumpWidget(
      brandScene(
        const [AppErrorState(message: 'Oops')],
        direction: TextDirection.ltr,
      ),
    );
    expect(find.text('Oops'), findsOneWidget);
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('all three states put their accent in the same slot', (
    tester,
  ) async {
    await tester.pumpWidget(
      brandScene(
        const [
          AppEmptyState(title: 'Nothing here'),
          AppErrorState(message: 'Something broke'),
          AppLoadingState(title: 'Loading'),
        ],
        direction: TextDirection.ltr,
      ),
    );
    final art = find.byType(AppStateArtView);
    expect(tester.getSize(art.at(0)).height, AppSize.stateArt);
    expect(tester.getSize(art.at(1)).height, AppSize.stateArt);
    // the loading state's spinner sits in a box of the art's size, so the
    // title starts at the same height in all three
    final slot = find
        .descendant(
          of: find.byType(AppLoadingState),
          matching: find.byType(SizedBox),
        )
        .first;
    expect(tester.getSize(slot).height, AppSize.stateArt);
  });
}
