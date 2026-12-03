import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'test_wrap.dart';

void main() {
  group('AppTextField', () {
    testWidgets('obscures text and writes to the controller', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        wrapForTest(
          AppTextField(
            label: 'Password',
            controller: controller,
            obscureText: true,
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'secret');
      expect(controller.text, 'secret');
      expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText,
        isTrue,
      );
    });

    testWidgets('label shows and RTL text entry works', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        wrapForTest(
          AppTextField(label: 'الاسم', controller: controller),
          direction: TextDirection.rtl,
        ),
      );
      expect(find.text('الاسم'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'علي');
      expect(controller.text, 'علي');
    });
  });

  group('AppStatusPill', () {
    testWidgets('every tone renders its label without errors', (tester) async {
      for (final tone in AppStatusTone.values) {
        await tester.pumpWidget(
          wrapForTest(AppStatusPill(label: 'x', tone: tone)),
        );
        expect(find.text('x'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('tones use distinct background colors', (tester) async {
      final colors = <Color?>{};
      for (final tone in AppStatusTone.values) {
        await tester.pumpWidget(
          wrapForTest(AppStatusPill(label: 'x', tone: tone)),
        );
        final box = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(AppStatusPill),
                matching: find.byType(Container),
              )
              .first,
        );
        colors.add((box.decoration as BoxDecoration).color);
      }
      expect(colors.length, greaterThan(1));
    });
  });

  group('AppImage', () {
    testWidgets('shows the error placeholder when the image fails', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapForTest(
          AppImage(
            image: MemoryImage(Uint8List.fromList([1, 2, 3])),
            width: 50,
            height: 50,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    });
  });
}
