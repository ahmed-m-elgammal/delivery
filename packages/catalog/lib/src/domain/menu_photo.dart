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
library;

/// The gateway's address, without a trailing slash. Pass it with
/// `--dart-define=MENU_PHOTO_BASE_URL=https://marketak-menu-photos.<account>.workers.dev`.
const menuPhotoBaseUrl = String.fromEnvironment('MENU_PHOTO_BASE_URL');

/// The customer-readable address of [imageKey], or null when there is nothing
/// to show: no key, or no photo service configured.
String? menuPhotoUrl(String? imageKey) {
  final key = imageKey?.trim() ?? '';
  final base = menuPhotoBaseUrl.trim();
  if (key.isEmpty || base.isEmpty) return null;
  // the stored key is menus/<vendor>/<file>; the public route re-adds 'menus/'
  final path = key.startsWith('menus/') ? key.substring('menus/'.length) : key;
  final trimmed = base.replaceAll(RegExp(r'/+$'), '');
  return '$trimmed/menu/$path';
}
