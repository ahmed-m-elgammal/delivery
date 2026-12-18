import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

final Uint8List _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

Widget _scene(List<Widget> children, {required TextDirection direction}) {
  // goldens must render the real brand theme, not the M3 default,
  // with real fonts, not the flutter_test Ahem tofu boxes
  return brandScene(children, direction: direction);
}

void main() {
  setUpAll(loadBrandFonts);

  Future<void> golden(
    WidgetTester tester,
    String name,
    List<Widget> children, {
    List<Widget>? arChildren,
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
    await tester.pumpWidget(
      _scene(arChildren ?? children, direction: TextDirection.rtl),
    );
    await shot();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/${name}_ar.png'),
    );
  }

  testWidgets('buttons and fields goldens', (tester) async {
    await golden(
      tester,
      'buttons',
      [
        AppButton(label: 'Continue', onPressed: () {}),
        const SizedBox(height: 8),
        const AppButton(label: 'Continue', onPressed: null),
        const SizedBox(height: 8),
        AppButton(
          label: 'See details',
          kind: AppButtonKind.secondary,
          onPressed: () {},
        ),
        const SizedBox(height: 8),
        const AppTextField(label: 'Phone number'),
      ],
      arChildren: [
        AppButton(label: 'متابعة', onPressed: () {}),
        const SizedBox(height: 8),
        const AppButton(label: 'متابعة', onPressed: null),
        const SizedBox(height: 8),
        AppButton(
          label: 'عرض التفاصيل',
          kind: AppButtonKind.secondary,
          onPressed: () {},
        ),
        const SizedBox(height: 8),
        const AppTextField(label: 'رقم الهاتف'),
      ],
    );
  });

  testWidgets('status and badge goldens', (tester) async {
    await golden(tester, 'status', const [
      AppStatusPill(label: 'Accepted', tone: AppStatusTone.success),
      SizedBox(height: 8),
      AppBadge(count: 4, child: Icon(Icons.shopping_cart_rounded)),
      SizedBox(height: 8),
      AppChip(label: 'Vegan', selected: true),
    ]);
  });

  testWidgets('cart button goldens', (tester) async {
    await golden(tester, 'cart_button', [
      AppCartButton(count: 3, onTap: () {}),
      const SizedBox(height: 16),
      // an empty cart shows the bare icon, never a zero over it
      AppCartButton(count: 0, onTap: () {}),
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
      QuantityStepper(value: 2, valueLabel: '2', decreaseLabel: 'Remove one', increaseLabel: 'Add another', onChanged: (_) {}),
      const SizedBox(height: 8),
      AppImage(image: MemoryImage(_pixel), width: 64, height: 64),
    ]);
  });

  testWidgets('contact actions goldens', (tester) async {
    await golden(
      tester,
      'contact_actions',
      [
        AppContactActions(
          callLabel: 'Call us',
          whatsAppLabel: 'WhatsApp us',
          onCall: () {},
          onWhatsApp: () {},
        ),
        const SizedBox(height: 8),
        // one action only: the other button is not drawn at all
        AppContactActions(
          callLabel: 'Call us',
          whatsAppLabel: 'WhatsApp us',
          onCall: () {},
        ),
      ],
      arChildren: [
        AppContactActions(
          callLabel: 'اتصل بنا',
          whatsAppLabel: 'كلمنا واتساب',
          onCall: () {},
          onWhatsApp: () {},
        ),
        const SizedBox(height: 8),
        AppContactActions(
          callLabel: 'اتصل بنا',
          whatsAppLabel: 'كلمنا واتساب',
          onCall: () {},
        ),
      ],
    );
  });
}
