/// Where a menu photo the vendor uploaded can be read by a customer.
///
/// The photo gateway stores photos in a private bucket under
/// `menus/<vendor>/<file>` and serves them to the vendor only
/// (workers/menu-photos). Its public route serves the same object at
/// `/menu/<vendor>/<file>`, which is what this builds.
///
/// The base address is a build value, like SUPABASE_URL, because it differs
/// between the test project and production. Empty means the app has no photo
/// service configured: every photo slot then draws the shared placeholder,
/// which is what a build with no vendor photos shows anyway.
///
/// Every lane that compiles a release passes it, from the repository variable
/// MENU_PHOTOS_URL or from `tools/cf_worker_url.sh marketak-menu-photos`, the
/// same derivation the dashboard build uses: android-apk, android-aab,
/// shorebird-release-android, shorebird-release-ios (its release and its patch
/// step) and shorebird-patch. Each of them refuses to build when neither
/// resolves, because a release that compiles an empty value here draws the
/// placeholder for every item photo and looks exactly like a menu with no
/// photos. `tools/check_release_defines.sh` fails a lane that drops the flag,
/// and `tools/check_menu_photo_define.sh` runs these tests with the value set,
/// so both branches are executed in CI.
library;

/// The gateway's address, without a trailing slash. Pass it with
/// `--dart-define=MENU_PHOTO_BASE_URL=https://marketak-menu-photos.<account>.workers.dev`.
const menuPhotoBaseUrl = String.fromEnvironment('MENU_PHOTO_BASE_URL');

/// The customer-readable address of [imageKey], or null when there is nothing
/// to show: no key, or no photo service configured.
///
/// This is the **thumbnail** address: the gateway stores a 256 px copy beside
/// every photo as `<uuid>.thumb.jpg`, and every slot in this app that shows an
/// item photo is 84 logical pixels (252 device pixels at 3x). Asking for the
/// 1200 px original to fill one is about thirteen times the bytes the screen
/// uses, which on a slow connection is the difference between a menu that fills
/// in half a second and one that takes eleven. Pass [full] for the big picture,
/// which is what a full-screen dish view will want when there is one.
///
/// [base] is the address to build on; it defaults to [menuPhotoBaseUrl] and
/// exists so a test (or a caller that already resolved the address) can supply
/// one without a compile-time define.
String? menuPhotoUrl(String? imageKey, {String? base, bool full = false}) {
  final key = imageKey?.trim() ?? '';
  final address = (base ?? menuPhotoBaseUrl).trim();
  if (key.isEmpty || address.isEmpty) return null;
  // the stored key is menus/<vendor>/<file>; the public route re-adds 'menus/'
  var path = key.startsWith('menus/') ? key.substring('menus/'.length) : key;
  if (!full) path = _thumbPath(path);
  final trimmed = address.replaceAll(RegExp(r'/+$'), '');
  return '$trimmed/menu/$path';
}

/// `<uuid>.<ext>` becomes `<uuid>.thumb.jpg`: the thumbnail the gateway stores
/// beside the photo, always JPEG because the dashboard draws it through a canvas.
String _thumbPath(String path) {
  final dot = path.lastIndexOf('.');
  if (dot <= 0) return '${path}.thumb.jpg';
  final stem = path.substring(0, dot);
  return '$stem.thumb.jpg';
}
