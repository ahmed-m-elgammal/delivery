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
    super.key,
  }) : url = null;

  const AppImage.network(
    this.url, {
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    super.key,
  }) : image = null;

  final ImageProvider? image;
  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.sm);
    final url = this.url;
    return ClipRRect(
      borderRadius: radius,
      child: url == null
          ? Image(
              image: image!,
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
                  _ImageFallback(width: width, height: height),
            )
          : CachedNetworkImage(
              imageUrl: url,
              cacheManager: AppImageCache.manager,
              width: width,
              height: height,
              fit: fit,
              placeholder: (context, url) =>
                  _ImagePlaceholder(width: width, height: height),
              errorWidget: (context, url, error) =>
                  _ImageFallback(width: width, height: height),
            ),
    );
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
