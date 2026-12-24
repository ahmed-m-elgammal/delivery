import 'package:cached_network_image/cached_network_image.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../image/app_image_cache.dart';
import 'app_shimmer.dart';
import 'app_skeleton.dart';

/// Network image with placeholder and error fallback, rounded by tokens.
///
/// [AppImage.network] is the way a remote image gets into the app: it reads
/// through [AppImageCache], so every product, vendor, category and banner
/// image shares one bounded disk cache. Pass [image] only for a provider the
/// app already holds in memory.
class AppImage extends StatelessWidget {
  const AppImage({
    required this.image,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = AppRadius.sm,
    this.fallback,
    super.key,
  }) : url = null;

  const AppImage.network(
    this.url, {
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = AppRadius.sm,
    this.fallback,
    super.key,
  }) : image = null;

  final ImageProvider? image;
  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;

  /// Corner radius of the clip. The menu row and the cart line take the
  /// default; the vendor logo block passes the radius its placeholder draws,
  /// so a picture and the tile it replaces have the same corners.
  final double radius;

  /// What a failed load draws. Null keeps the shared broken-image tile.
  ///
  /// A slot with a designed empty state passes that instead: a menu photo the
  /// gateway no longer has is a photo that is not there, not a fault, and the
  /// shop tile reads the same as the slot an item with no photo already draws.
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    final url = this.url;
    final failed = fallback;
    return ClipRRect(
      borderRadius: corners,
      child: url == null
          ? Image(
              image: _decodeAsset(context, image!),
              width: width,
              height: height,
              fit: fit,
              // a shimmering block instead of a spinner (tasks 5.21): the
              // photo slot keeps its shape while the bytes arrive
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return _ImagePlaceholder(width: width, height: height);
              },
              errorBuilder: (context, error, stack) =>
                  failed ?? _ImageFallback(width: width, height: height),
            )
          : LayoutBuilder(
              builder: (context, constraints) => CachedNetworkImage(
                imageUrl: url,
                cacheManager: AppImageCache.manager,
                width: width,
                height: height,
                fit: fit,
                // A vendor's photo arrives at camera resolution and lands in a
                // slot 84 logical px wide, so decoding it whole holds twelve
                // megapixels of bitmap to paint a thumbnail. Decode at the
                // slot's own size instead. The disk cache keeps the original
                // bytes, so a larger slot still gets the full picture, and a
                // replaced photo still arrives as a new address.
                memCacheWidth: _decodeWidth(context, constraints),
                placeholder: (context, url) =>
                    _ImagePlaceholder(width: width, height: height),
                errorWidget: (context, url, error) =>
                    failed ?? _ImageFallback(width: width, height: height),
              ),
            ),
    );
  }

  /// The same rule for a bundled asset: a 56 px tile on a 3x screen paints
  /// 168 device px, so it decodes at that size instead of holding the largest
  /// variant on disk. A slot with no size keeps the provider as it came.
  ImageProvider _decodeAsset(BuildContext context, ImageProvider provider) {
    final slot = width ?? height;
    if (slot == null || !slot.isFinite || slot <= 0) return provider;
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final pixels = (slot * ratio).round();
    if (pixels <= 0) return provider;
    return ResizeImage(provider, width: pixels, allowUpscaling: false);
  }

  /// The slot's width in device pixels, or null when the slot has no width to
  /// read (an unbounded box), in which case the image decodes at its own size.
  int? _decodeWidth(BuildContext context, BoxConstraints constraints) {
    final slot =
        width ?? (constraints.hasBoundedWidth ? constraints.maxWidth : null);
    if (slot == null || !slot.isFinite || slot <= 0) return null;
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final pixels = (slot * ratio).round();
    return pixels > 0 ? pixels : null;
  }
}

/// The same shimmering block #297 uses for a photo slot waiting on bytes.
class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(child: AppSkeleton(width: width, height: height));
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback({this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.broken_image_rounded),
    );
  }
}
