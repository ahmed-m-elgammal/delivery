import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  group('AppImageCache', () {
    test('caps the disk cache at 200 files', () {
      expect(AppImageCache.maxObjects, 200);
    });

    test('expires a file after 14 days', () {
      expect(AppImageCache.maxAge, const Duration(days: 14));
    });

    test('keeps its own cache key, apart from the package default', () {
      expect(AppImageCache.key, 'app_image_disk_cache');
    });
  });
}
