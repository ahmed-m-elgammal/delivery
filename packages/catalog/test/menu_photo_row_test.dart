import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/menu_item_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// An item that has a photo on the server, drawn as a menu row.
///
/// This is the pair of tests that would have caught the release bug: the row
/// read the photo address from a build value nothing passed, so an item with a
/// photo drew the same shop tile as an item without one, in every build that
/// reached a phone, and no test noticed because no test ever set the value.
const _withPhoto = Product(
  id: 'shawarma',
  nameEn: 'Shawarma',
  nameAr: 'شاورما',
  sectionId: 'grills',
  pricePiasters: 7000,
  descriptionEn: 'Bread, chicken and garlic sauce',
  descriptionAr: 'خبز ودجاج وصوص ثوم',
  imageKey: 'menus/vendor-1/photo.png',
);

Widget _host(Product product) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(body: MenuItemRow(product: product, onAdd: () {})),
);

void main() {
  testWidgets('an item with no photo draws the empty slot', (tester) async {
    await tester.pumpWidget(
      _host(
        const Product(
          id: 'tea',
          nameEn: 'Tea',
          nameAr: 'شاي',
          sectionId: 'drinks',
          pricePiasters: 1500,
          descriptionEn: 'Mint tea',
          descriptionAr: 'شاي بالنعناع',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppPhotoPlaceholder), findsOneWidget);
    expect(find.byType(AppImage), findsNothing);
  });

  testWidgets('an item with a photo and no photo service draws the same slot', (
    tester,
  ) async {
    if (menuPhotoBaseUrl.isNotEmpty) {
      markTestSkipped(
        'this run has MENU_PHOTO_BASE_URL set; the case below covers it',
      );
      return;
    }
    await tester.pumpWidget(_host(_withPhoto));
    await tester.pumpAndSettle();
    expect(
      find.byType(AppPhotoPlaceholder),
      findsOneWidget,
      reason: 'with no address there is nothing to load, and the row must '
          'still look finished rather than broken',
    );
    expect(find.byType(AppImage), findsNothing);
  });

  testWidgets('an item with a photo asks for the photo when there is an '
      'address', (tester) async {
    if (menuPhotoBaseUrl.isEmpty) {
      markTestSkipped(
        'no MENU_PHOTO_BASE_URL in this run; '
        'tools/check_menu_photo_define.sh runs it with one',
      );
      return;
    }
    await tester.pumpWidget(_host(_withPhoto));
    await tester.pump();
    expect(find.byType(AppImage), findsOneWidget);
    expect(find.byType(AppPhotoPlaceholder), findsNothing);
  });
}
