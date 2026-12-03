import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

void main() {
  test('brandTestTheme uses Roboto with Noto Sans Arabic fallback', () {
    final theme = brandTestTheme();
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Roboto');
    expect(
        theme.textTheme.bodyMedium?.fontFamilyFallback, ['NotoSansArabic']);
  });
}
