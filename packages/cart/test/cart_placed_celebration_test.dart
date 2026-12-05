import 'package:cart/cart.dart';
import 'package:cart/src/presentation/widgets/cart_placed_state.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The celebration beat on the placed screen: one success haptic when the
/// state appears, and success art that plays once and rests.
void main() {
  setUpAll(loadBrandFonts);

  Widget placed(Locale locale) => MaterialApp(
    locale: locale,
    theme: brandTestTheme(),
    localizationsDelegates: const [
      ...CartLocalizations.localizationsDelegates,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: CartLocalizations.supportedLocales,
    home: Scaffold(
      body: CartPlacedState(displayId: '1043', onTrack: () {}),
    ),
  );

  group('success haptic', () {
    late List<Object?> haptics;

    setUp(() {
      haptics = [];
      AppHaptics.turnOnForTests();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add(call.arguments);
            }
            return null;
          });
    });

    tearDown(() {
      AppHaptics.turnOffForTests();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    testWidgets('plays once when the placed state appears', (tester) async {
      await tester.pumpWidget(placed(const Locale('en')));
      await tester.pump();
      expect(haptics, hasLength(1));
      expect(haptics.single, 'HapticFeedbackType.lightImpact');
    });

    testWidgets('does not replay when the screen rebuilds', (tester) async {
      await tester.pumpWidget(placed(const Locale('en')));
      await tester.pump();
      await tester.pumpWidget(placed(const Locale('en')));
      await tester.pump();
      expect(haptics, hasLength(1));
    });

    testWidgets('stays silent while haptics are off for tests', (tester) async {
      AppHaptics.turnOffForTests();
      await tester.pumpWidget(placed(const Locale('en')));
      await tester.pump();
      expect(haptics, isEmpty);
    });

    testWidgets('the whole place-order flow plays it once', (tester) async {
      await pumpCart(
        tester,
        const Locale('en'),
        empty: false,
        size: const Size(1170, 2532),
        place: true,
      );
      await tester.pumpAndSettle();
      expect(haptics, hasLength(1));
    });
  });

  group('success art', () {
    testWidgets('plays once and rests with motion on', (tester) async {
      await tester.pumpWidget(placed(const Locale('en')));
      await tester.pump();
      expect(find.byType(AppStateArtView), findsOneWidget);
      // long enough for the one-shot accent to finish
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('holds a still frame with motion off', (tester) async {
      AppMotion.turnOffForTests();
      addTearDown(AppMotion.turnOnForTests);
      await tester.pumpWidget(placed(const Locale('ar')));
      await tester.pump();
      expect(find.byType(AppStateArtView), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
