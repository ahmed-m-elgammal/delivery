import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The pin's shape and the credit's direction, both of which a reviewer sees
/// rather than reads.
void main() {
  setUpAll(loadBrandFonts);

  Widget host(VendorMapPin pin) => MaterialApp(
    theme: brandTestTheme(),
    home: Center(child: pin),
  );

  Future<Rect> dotOf(WidgetTester tester, {PinLabelSlot? slot}) async {
    await tester.pumpWidget(
      host(
        VendorMapPin(
          label: 'Abu Tarek Restaurant',
          status: VendorStatus.open,
          selected: false,
          slot: slot,
        ),
      ),
    );
    return tester.getRect(find.byType(Container).first);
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
        host(
          VendorMapPin(
            label: 'Nour Bakery',
            status: VendorStatus.open,
            selected: false,
            slot: slot,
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

  testWidgets('the ring says open, busy or closed', (tester) async {
    Future<Color?> ring(VendorStatus status) async {
      await tester.pumpWidget(
        host(VendorMapPin(label: 'x', status: status, selected: false)),
      );
      final box = tester.widget<Container>(find.byType(Container).first);
      return (box.decoration as BoxDecoration).color;
    }

    expect(await ring(VendorStatus.open), AppColors.primary);
    expect(await ring(VendorStatus.busy), AppColors.warning);
    final closed = await ring(VendorStatus.closed);
    expect(closed, AppColors.textSecondary);
    expect(
      closed,
      isNot(AppColors.neutralTint),
      reason: 'the tint that read as a ghost on the map',
    );
  });

  testWidgets('a closed pin dims its face only', (tester) async {
    Future<double?> faceOpacity(VendorStatus status) async {
      await tester.pumpWidget(
        host(
          VendorMapPin(
            label: 'x',
            status: status,
            selected: false,
            typeCode: 'restaurant',
          ),
        ),
      );
      final opacities = tester
          .widgetList<Opacity>(find.byType(Opacity))
          .map((widget) => widget.opacity);
      return opacities.isEmpty ? null : opacities.first;
    }

    expect(await faceOpacity(VendorStatus.open), isNull);
    expect(await faceOpacity(VendorStatus.closed), AppOpacity.dimmed);
  });

  testWidgets('the chosen pin scales up and gets a primary border', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const VendorMapPin(
          label: 'x',
          status: VendorStatus.open,
          selected: false,
        ),
      ),
    );
    final plain = tester.getRect(find.byType(Container).first);

    await tester.pumpWidget(
      host(
        const VendorMapPin(
          label: 'x',
          status: VendorStatus.open,
          selected: true,
        ),
      ),
    );
    final lifted = tester.getRect(find.byType(Container).first);
    expect(
      lifted.width,
      moreOrLessEquals(VendorMapPin.dot * VendorMapPin.selectedScale),
    );
    expect(
      lifted.height,
      moreOrLessEquals(VendorMapPin.dot * VendorMapPin.selectedScale),
    );
    expect(lifted.width, greaterThan(plain.width));
    final borders = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((widget) => widget.decoration)
        .whereType<BoxDecoration>()
        .where((decoration) => decoration.shape == BoxShape.circle)
        .map((decoration) => decoration.border)
        .whereType<Border>()
        .toList();
    expect(borders, hasLength(1));
    expect(borders.single.top.color, AppColors.primary);
  });

  testWidgets('without a logo the kind glyph is the badge face', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const VendorMapPin(
          label: 'x',
          status: VendorStatus.open,
          selected: false,
          typeCode: 'restaurant',
        ),
      ),
    );
    expect(find.byIcon(Icons.restaurant_rounded), findsOneWidget);
    final discs = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((widget) => widget.decoration)
        .whereType<BoxDecoration>()
        .where(
          (decoration) => decoration.color == AppColors.kindDiscRestaurant,
        );
    expect(discs, isNotEmpty);
  });

  testWidgets(
    'an uploaded logo replaces the glyph when photos are configured',
    (tester) async {
      await tester.pumpWidget(
        host(
          const VendorMapPin(
            label: 'x',
            status: VendorStatus.open,
            selected: false,
            typeCode: 'restaurant',
            logoKey: 'brands/v/logo.jpg',
          ),
        ),
      );
      if (menuPhotoBaseUrl.isEmpty) {
        expect(find.byType(AppImage), findsNothing);
        expect(find.byIcon(Icons.restaurant_rounded), findsOneWidget);
        return;
      }
      expect(find.byType(AppImage), findsOneWidget);
    },
  );

  testWidgets('the name is a bordered semibold pill', (tester) async {
    await tester.pumpWidget(
      host(
        const VendorMapPin(
          label: 'Nour Bakery',
          status: VendorStatus.open,
          selected: false,
          slot: PinLabelSlot.below,
        ),
      ),
    );
    final text = tester.widget<Text>(find.text('Nour Bakery'));
    expect(text.style?.fontWeight, AppFontWeights.semibold);
    final pill = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((widget) => widget.decoration)
        .whereType<BoxDecoration>()
        .where(
          (decoration) =>
              decoration.color == AppColors.surface &&
              decoration.border != null &&
              decoration.borderRadius != null,
        )
        .toList();
    expect(pill, hasLength(1));
    expect((pill.single.border! as Border).top.color, AppColors.border);
    expect(pill.single.boxShadow, AppShadow.mapLabel);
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
