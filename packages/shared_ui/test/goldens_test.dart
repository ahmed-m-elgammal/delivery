import 'dart:convert';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

final Uint8List _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

Widget _scene(List<Widget> children, {required TextDirection direction}) {
  // goldens must render the real brand theme, not the M3 default
  return MaterialApp(
    theme: AppTheme.light(),
    home: Directionality(
      textDirection: direction,
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    ),
  );
}

void main() {
  Future<void> golden(
    WidgetTester tester,
    String name,
    List<Widget> children, {
    bool settle = true,
  }) async {
    // Infinite animations (the loader) cannot pumpAndSettle; pump once.
    Future<void> shot() => settle ? tester.pumpAndSettle() : tester.pump();
    await tester.pumpWidget(_scene(children, direction: TextDirection.ltr));
    await shot();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/${name}_en.png'),
    );
    await tester.pumpWidget(_scene(children, direction: TextDirection.rtl));
    await shot();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/${name}_ar.png'),
    );
  }

  testWidgets('buttons and fields goldens', (tester) async {
    await golden(tester, 'buttons', const [
      AppButton(label: 'Continue', onPressed: null),
      SizedBox(height: 8),
      AppTextField(label: 'Phone number'),
    ]);
  });

  testWidgets('status and badge goldens', (tester) async {
    await golden(tester, 'status', const [
      AppStatusPill(label: 'Accepted', tone: AppStatusTone.success),
      SizedBox(height: 8),
      AppBadge(count: 4, child: Icon(Icons.shopping_cart_outlined)),
      SizedBox(height: 8),
      AppChip(label: 'Vegan', selected: true),
    ]);
  });

  testWidgets('states goldens', (tester) async {
    await golden(tester, 'states', const [
      AppCard(
        child: PriceLabel(amount: '45.00', currency: 'EGP'),
      ),
      SizedBox(height: 8),
      AppLoader(label: 'Loading'),
    ], settle: false);
  });

  testWidgets('stepper and image goldens', (tester) async {
    await golden(tester, 'stepper', [
      QuantityStepper(value: 2, valueLabel: '2', onChanged: (_) {}),
      const SizedBox(height: 8),
      AppImage(image: MemoryImage(_pixel), width: 64, height: 64),
    ]);
  });
}
