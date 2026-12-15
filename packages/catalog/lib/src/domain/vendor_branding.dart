/// Where a vendor's logo and cover can be read by a customer.
///
/// The menu photo gateway (workers/menu-photos) stores them in the same private
/// bucket as the menu photos, under `brands/<vendor>/<file>`, and serves them to
/// anybody at `/brand/<vendor>/<file>`. This builds that address, the way
/// [menuPhotoUrl] builds the menu route.
///
/// The base address is the same build value, so a release lane that already
/// passes the photo address needs nothing new here. Empty means the app has no
/// photo service configured: every picture slot then draws the shared
/// placeholder, which is what a build with no vendor pictures shows anyway.
library;

import 'menu_photo.dart';

/// The customer-readable address of [imageKey], or null when there is nothing to
/// show: no key, or no photo service configured.
///
/// [base] is the address to build on; it defaults to [menuPhotoBaseUrl] and
/// exists so a test (or a caller that already resolved the address) can supply
/// one without a compile-time define.
String? brandingPhotoUrl(String? imageKey, {String? base}) {
  final key = imageKey?.trim() ?? '';
  final address = (base ?? menuPhotoBaseUrl).trim();
  if (key.isEmpty || address.isEmpty) return null;
  // the stored key is brands/<vendor>/<file>; the public route re-adds 'brands/'
  final path = key.startsWith('brands/')
      ? key.substring('brands/'.length)
      : key;
  final trimmed = address.replaceAll(RegExp(r'/+$'), '');
  return '$trimmed/brand/$path';
}
