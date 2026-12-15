import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_cover_header.dart';
import 'package:catalog/src/presentation/widgets/vendor_logo_block.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// A vendor that uploaded a logo and a cover, drawn in the two slots that show
/// them.
///
/// This is the pair of tests that would have caught the same release bug the
/// menu photo row has: the slots read the picture address from a build value,
/// so a plain `flutter test` only ever runs the "no photo service" branch.
/// tools/check_menu_photo_define.sh runs this file again with the address set,
/// so the branch a release build takes is executed instead of reasoned about.
const _logoKey = 'brands/vendor-1/logo.jpg';
const _coverKey = 'brands/vendor-1/cover.jpg';

/// A cart with nothing in it: these tests are about the picture, not the badge.
ValueListenable<CartSnapshot> _emptyCart() =>
    ValueNotifier<CartSnapshot>(const CartSnapshot(itemCount: 0, totalPiasters: 0));

Widget _host(Widget child) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('a vendor with no logo draws the type glyph tile', (tester) async {
    await tester.pumpWidget(
      _host(const VendorLogoBlock(status: VendorStatus.open)),
    );
    await tester.pump();
    expect(find.byType(AppImage), findsNothing);
    expect(find.byType(AppPhotoPlaceholder), findsOneWidget);
  });

  testWidgets('a vendor with no cover draws the placeholder band', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        VendorCoverHeader(cart: _emptyCart(), scale: 1),
      ),
    );
    await tester.pump();
    expect(find.byType(AppImage), findsNothing);
    expect(find.byType(AppPhotoPlaceholder), findsOneWidget);
  });

  // Runs the branch a release build takes; skipped without the define, which is
  // what a plain `flutter test` has.
  testWidgets('an uploaded logo is the picture in the block', (tester) async {
    await tester.pumpWidget(
      _host(
        const VendorLogoBlock(
          status: VendorStatus.open,
          logoKey: _logoKey,
        ),
      ),
    );
    await tester.pump();
    if (menuPhotoBaseUrl.isEmpty) {
      expect(find.byType(AppImage), findsNothing);
      return;
    }
    expect(find.byType(AppImage), findsOneWidget);
  });

  testWidgets('an uploaded cover is the picture in the header', (tester) async {
    await tester.pumpWidget(
      _host(
        VendorCoverHeader(
          cart: _emptyCart(),
          scale: 1,
          coverKey: _coverKey,
        ),
      ),
    );
    await tester.pump();
    if (menuPhotoBaseUrl.isEmpty) {
      expect(find.byType(AppImage), findsNothing);
      return;
    }
    expect(find.byType(AppImage), findsOneWidget);
  });
}
