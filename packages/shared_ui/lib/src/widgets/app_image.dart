import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_shimmer.dart';
import 'app_skeleton.dart';

/// Network image with placeholder and error fallback, rounded by tokens.
class AppImage extends StatelessWidget {
  const AppImage({
    required this.image,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    super.key,
  });

  final ImageProvider image;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.sm);
    return ClipRRect(
      borderRadius: radius,
      child: Image(
        image: image,
        width: width,
        height: height,
        fit: fit,
        // a shimmering block instead of a spinner (tasks 5.21): the
        // photo slot keeps its shape while the bytes arrive
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return AppShimmer(
            child: AppSkeleton(width: width, height: height),
          );
        },
        errorBuilder: (context, error, stack) => Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Icon(Icons.broken_image_rounded),
        ),
      ),
    );
  }
}
