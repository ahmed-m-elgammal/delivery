import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('a failed load keeps the shared broken-image tile', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: AppImage(
            image: NetworkImage('https://invalid.example/x.png'),
            width: 64,
            height: 64,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.broken_image_rounded), findsOneWidget);
  });

  testWidgets('a slot with its own empty state draws that instead', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: AppImage(
            image: NetworkImage('https://invalid.example/x.png'),
            width: 64,
            height: 64,
            fallback: Text('no photo'),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('no photo'), findsOneWidget);
    expect(find.byIcon(Icons.broken_image_rounded), findsNothing);
  });

  testWidgets('a network photo decodes at its slot size, not its own', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(
        Center(
          child: SizedBox(
            width: 84,
            height: 84,
            // the menu row's photo slot (AppSize.menuPhoto) at 3x
            child: AppImage.network('https://photos.example.test/menu/v/f.png'),
          ),
        ),
      ),
    );
    await tester.pump();
    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(image.memCacheWidth, 252);
  });
}
