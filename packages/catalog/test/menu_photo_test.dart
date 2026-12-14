import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// The address the customer app builds for a vendor's menu photo.
///
/// The gateway stores the object at `menus/<vendor>/<file>` and serves it to
/// anybody at `/menu/<vendor>/<file>`, so the path half is fixed. The base is
/// the part that can go wrong, and an empty one is the whole difference between
/// a photo and the placeholder on every item in the app.
void main() {
  const base = 'https://marketak-menu-photos.example.workers.dev';

  test('no key means no address', () {
    expect(menuPhotoUrl(null, base: base), isNull);
    expect(menuPhotoUrl('', base: base), isNull);
    expect(menuPhotoUrl('   ', base: base), isNull);
  });

  test('no photo service means no address', () {
    expect(menuPhotoUrl('menus/v/f.png', base: ''), isNull);
    expect(menuPhotoUrl('menus/v/f.png', base: '   '), isNull);
  });

  test('a stored key becomes the public route', () {
    expect(
      menuPhotoUrl('menus/vendor-1/photo.png', base: base),
      '$base/menu/vendor-1/photo.png',
    );
  });

  test('a key without the menus prefix lands on the same route', () {
    expect(
      menuPhotoUrl('vendor-1/photo.png', base: base),
      '$base/menu/vendor-1/photo.png',
    );
  });

  test('a trailing slash on the base is not doubled', () {
    expect(
      menuPhotoUrl('menus/v/f.png', base: '$base//'),
      '$base/menu/v/f.png',
    );
  });

  test('a padded key is trimmed', () {
    expect(
      menuPhotoUrl('  menus/v/f.png  ', base: base),
      '$base/menu/v/f.png',
    );
  });

  test('the address a release compiles in is used', () {
    // A plain `flutter test` runs with no define, which is the "no photo
    // service" branch above. tools/check_menu_photo_define.sh runs this file
    // again with MENU_PHOTO_BASE_URL set, so the branch a release build takes
    // is executed rather than only reasoned about.
    if (menuPhotoBaseUrl.isEmpty) {
      markTestSkipped(
        'no MENU_PHOTO_BASE_URL in this run; '
        'tools/check_menu_photo_define.sh runs it with one',
      );
      return;
    }
    expect(
      menuPhotoUrl('menus/vendor-1/photo.png'),
      '$menuPhotoBaseUrl/menu/vendor-1/photo.png',
    );
  });
}
