import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The pin's shape and the credit's direction, both of which a reviewer sees
/// rather than reads.
void main() {
  setUpAll(loadBrandFonts);

  Future<Rect> dotOf(WidgetTester tester, {PinLabelSlot? slot}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        home: Center(
          child: VendorMapPin(
            label: 'Abu Tarek Restaurant',
            closed: false,
            selected: false,
            slot: slot,
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(Container).first);
    return box;
  }

  testWidgets('the dot never moves, wherever the name goes', (tester) async {
    final bare = await dotOf(tester);
    for (final slot in PinLabelSlot.values) {
      final withLabel = await dotOf(tester, slot: slot);
      expect(
        withLabel,
        bare,
        reason: 'the dot must not move when the name changes side ($slot)',
      );
    }
  });

  testWidgets('the name is on the side the plan chose', (tester) async {
    Future<Rect> labelOf(PinLabelSlot slot) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: brandTestTheme(),
          home: Center(
            child: VendorMapPin(
              label: 'Nour Bakery',
              closed: false,
              selected: false,
              slot: slot,
            ),
          ),
        ),
      );
      return tester.getRect(find.text('Nour Bakery'));
    }

    final dot = await dotOf(tester);
    final below = await labelOf(PinLabelSlot.below);
    final above = await labelOf(PinLabelSlot.above);
    final right = await labelOf(PinLabelSlot.right);
    final left = await labelOf(PinLabelSlot.left);

    expect(below.top, greaterThan(dot.bottom));
    expect(above.bottom, lessThan(dot.top));
    expect(right.left, greaterThan(dot.right));
    expect(left.right, lessThan(dot.left));
  });

  testWidgets('the closed pin is solid, not a pale outline', (tester) async {
    Future<Color?> dot(bool closed) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: brandTestTheme(),
          home: Center(
            child: VendorMapPin(
              label: 'x',
              closed: closed,
              selected: false,
              slot: null,
            ),
          ),
        ),
      );
      final box = tester.widget<Container>(find.byType(Container).first);
      return (box.decoration as BoxDecoration).color;
    }

    final open = await dot(false);
    final closed = await dot(true);
    expect(open, AppColors.primary);
    expect(closed, AppColors.textSecondary);
    expect(
      closed,
      isNot(AppColors.neutralTint),
      reason: 'the tint that read as a ghost on the map',
    );
  });

  testWidgets('the credit reads left to right inside an Arabic screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MapCredit(
              text: '© OpenStreetMap contributors',
              onOpen: () {},
            ),
          ),
        ),
      ),
    );
    final text = tester.widget<Text>(find.text('© OpenStreetMap contributors'));
    expect(text.textDirection, TextDirection.ltr);
  });
}
