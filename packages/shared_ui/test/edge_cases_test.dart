import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'test_wrap.dart';

void main() {
  group('QuantityStepper bounds', () {
    testWidgets('minus is disabled at min, plus works', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        wrapForTest(
          QuantityStepper(value: 1, valueLabel: '1', decreaseLabel: 'Remove one', increaseLabel: 'Add another', onChanged: seen.add),
        ),
      );
      await tester.tap(find.byIcon(Icons.remove_rounded));
      await tester.tap(find.byIcon(Icons.add_rounded));
      expect(seen, [2]);
      final minus = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.remove_rounded),
      );
      expect(minus.onPressed, isNull);
    });

    testWidgets('plus is disabled at max', (tester) async {
      final seen = <int>[];
      await tester.pumpWidget(
        wrapForTest(
          QuantityStepper(
            value: 5,
            valueLabel: '5',
            decreaseLabel: 'Remove one',
            increaseLabel: 'Add another',
            max: 5,
            onChanged: seen.add,
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.tap(find.byIcon(Icons.remove_rounded));
      expect(seen, [4]);
      final plus = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.add_rounded),
      );
      expect(plus.onPressed, isNull);
    });

    testWidgets('value below min still allows nothing below it', (
      tester,
    ) async {
      final seen = <int>[];
      await tester.pumpWidget(
        wrapForTest(
          QuantityStepper(
            value: 0,
            valueLabel: '0',
            decreaseLabel: 'Remove one',
            increaseLabel: 'Add another',
            min: 0,
            onChanged: seen.add,
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.remove_rounded));
      expect(seen, isEmpty);
    });

    testWidgets('shows the caller label verbatim, not the raw value', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapForTest(
          QuantityStepper(value: 3, valueLabel: '12', decreaseLabel: 'Remove one', increaseLabel: 'Add another', onChanged: (_) {}),
          direction: TextDirection.rtl,
        ),
      );
      expect(find.text('12'), findsOneWidget);
      expect(find.text('3'), findsNothing);
    });

    testWidgets('buttons meet the 48 px tap target', (tester) async {
      await tester.pumpWidget(
        wrapForTest(
          QuantityStepper(value: 2, valueLabel: '2', decreaseLabel: 'Remove one', increaseLabel: 'Add another', onChanged: (_) {}),
        ),
      );
      for (final icon in [Icons.add_rounded, Icons.remove_rounded]) {
        final size = tester.getSize(find.widgetWithIcon(IconButton, icon));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
    });
  });

  group('AppButton states', () {
    testWidgets('null onPressed is disabled for every kind', (tester) async {
      for (final kind in AppButtonKind.values) {
        var taps = 0;
        await tester.pumpWidget(
          wrapForTest(AppButton(label: 'Go', onPressed: null, kind: kind)),
        );
        await tester.tap(find.text('Go'), warnIfMissed: false);
        expect(taps, 0);
      }
    });

    testWidgets('loading hides the label and ignores taps for every kind', (
      tester,
    ) async {
      for (final kind in AppButtonKind.values) {
        var taps = 0;
        await tester.pumpWidget(
          wrapForTest(
            AppButton(
              label: 'Go',
              loading: true,
              kind: kind,
              onPressed: () => taps++,
            ),
          ),
        );
        expect(find.text('Go'), findsNothing);
        expect(find.byType(AppSpinner), findsOneWidget);
        await tester.tap(find.byType(AppButton), warnIfMissed: false);
        expect(taps, 0);
      }
    });

    testWidgets('meets the 48 px minimum height', (tester) async {
      await tester.pumpWidget(
        wrapForTest(AppButton(label: 'Go', onPressed: () {})),
      );
      expect(
        tester.getSize(find.byType(AppButton)).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('long label does not overflow on a narrow screen at 2x text', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapForTest(
          AppButton(
            label: 'A very long button label that needs wrapping to fit',
            onPressed: () {},
          ),
          width: 200,
          textScale: 2,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('PriceLabel', () {
    testWidgets('amount only, and amount with currency', (tester) async {
      await tester.pumpWidget(wrapForTest(const PriceLabel(amount: '25.00')));
      expect(find.text('25.00'), findsOneWidget);
      await tester.pumpWidget(
        wrapForTest(const PriceLabel(amount: '25.00', currency: 'EGP')),
      );
      expect(find.text('25.00 EGP'), findsOneWidget);
    });

    testWidgets('large uses a bigger style than normal', (tester) async {
      await tester.pumpWidget(wrapForTest(const PriceLabel(amount: '1')));
      final normal = tester.widget<Text>(find.text('1')).style?.fontSize;
      await tester.pumpWidget(
        wrapForTest(const PriceLabel(amount: '1', large: true)),
      );
      final large = tester.widget<Text>(find.text('1')).style?.fontSize;
      expect(large, greaterThan(normal!));
    });

    testWidgets('renders in RTL with Arabic digits as given', (tester) async {
      await tester.pumpWidget(
        wrapForTest(
          const PriceLabel(amount: '25.00', currency: 'ج.م'),
          direction: TextDirection.rtl,
        ),
      );
      expect(find.text('25.00 ج.م'), findsOneWidget);
    });
  });

  group('State screens', () {
    testWidgets('empty state hides the action when no label is given', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapForTest(const AppEmptyState(title: 'Nothing here')),
      );
      expect(find.text('Nothing here'), findsOneWidget);
      expect(find.byType(AppButton), findsNothing);
    });

    testWidgets('empty state action fires', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        wrapForTest(
          AppEmptyState(
            title: 'Nothing',
            message: 'Add something',
            actionLabel: 'Add',
            onAction: () => taps++,
          ),
        ),
      );
      expect(find.text('Add something'), findsOneWidget);
      await tester.tap(find.text('Add'));
      expect(taps, 1);
    });

    testWidgets('error state retry fires and the message shows', (
      tester,
    ) async {
      var retries = 0;
      await tester.pumpWidget(
        wrapForTest(
          AppErrorState(
            message: 'Something went wrong',
            retryLabel: 'Retry',
            onRetry: () => retries++,
          ),
        ),
      );
      expect(find.text('Something went wrong'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    });

    testWidgets('error state without retry has no button', (tester) async {
      await tester.pumpWidget(
        wrapForTest(const AppErrorState(message: 'Oops')),
      );
      expect(find.byType(AppButton), findsNothing);
    });

    testWidgets('state screens survive narrow width and large text', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapForTest(
          const AppErrorState(
            message: 'A long error message that has to wrap across lines',
            retryLabel: 'Retry now',
          ),
          width: 220,
          textScale: 2,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
