import 'package:core/core.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// The one disk cache every remote image in the app goes through.
///
/// Cap: [maxObjects] files. Anything older than [maxAge] is expired.
/// flutter_cache_manager enforces both on every download: it drops the least
/// recently used entries once the store holds more than [maxObjects], and it
/// treats a file past [maxAge] as a miss and fetches it again. [sweep] is the
/// extra pass for a phone that sits idle and never downloads anything.
abstract final class AppImageCache {
  static const int maxObjects = 200;
  static const Duration maxAge = AppDuration.imageCacheTtl;
  static const String key = 'app_image_disk_cache';

  static final Config config = Config(
    key,
    stalePeriod: maxAge,
    maxNrOfCacheObjects: maxObjects,
  );

  static final CacheManager manager = CacheManager(config);

  /// Deletes every stored file past [maxAge]. Call it once the app is up.
  static Future<void> sweep() async {
    final old = await config.repo.getOldObjects(maxAge);
    for (final object in old) {
      await manager.removeFile(object.url);
    }
  }
}
