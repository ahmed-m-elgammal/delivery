import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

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
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            width: width,
            height: height,
            alignment: Alignment.center,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (context, error, stack) => Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Icon(Icons.broken_image_outlined),
        ),
      ),
    );
  }
}
