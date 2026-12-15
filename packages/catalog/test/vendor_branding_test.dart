import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// The address the customer app builds for a vendor's logo and cover.
///
/// The gateway stores the object at `brands/<vendor>/<file>` and serves it to
/// anybody at `/brand/<vendor>/<file>`, so the path half is fixed. The base is
/// the part that can go wrong, and an empty one is the whole difference between
/// a vendor's own logo and the placeholder on every card and page.
void main() {
  const base = 'https://marketak-menu-photos.example.workers.dev';

  test('no key means no address', () {
    expect(brandingPhotoUrl(null, base: base), isNull);
    expect(brandingPhotoUrl('', base: base), isNull);
    expect(brandingPhotoUrl('   ', base: base), isNull);
  });

  test('no photo service means no address', () {
    expect(brandingPhotoUrl('brands/v/f.png', base: ''), isNull);
    expect(brandingPhotoUrl('brands/v/f.png', base: '   '), isNull);
  });

  test('a stored key becomes the public route', () {
    expect(
      brandingPhotoUrl('brands/vendor-1/logo.png', base: base),
      '$base/brand/vendor-1/logo.png',
    );
  });

  test('a key without the brands prefix lands on the same route', () {
    expect(
      brandingPhotoUrl('vendor-1/logo.png', base: base),
      '$base/brand/vendor-1/logo.png',
    );
  });

  test('a trailing slash on the base is not doubled', () {
    expect(
      brandingPhotoUrl('brands/v/f.png', base: '$base//'),
      '$base/brand/v/f.png',
    );
  });

  test('a padded key is trimmed', () {
    expect(
      brandingPhotoUrl('  brands/v/f.png  ', base: base),
      '$base/brand/v/f.png',
    );
  });

  test('a logo and a menu photo never build the same address', () {
    const key = 'v/f.png';
    expect(
      brandingPhotoUrl('brands/$key', base: base),
      isNot(menuPhotoUrl('menus/$key', base: base)),
    );
  });
}
