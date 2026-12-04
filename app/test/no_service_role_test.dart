import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no service-role key or name appears in any Dart source', () {
    final roots = [Directory('lib'), Directory('../packages')];
    final hits = <String>[];
    for (final root in roots) {
      if (!root.existsSync()) continue;
      for (final f in root.listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        if (f.path.contains(
          '${Platform.pathSeparator}test${Platform.pathSeparator}',
        )) {
          continue;
        }
        if (f.readAsStringSync().toLowerCase().contains('service_role')) {
          hits.add(f.path);
        }
      }
    }
    expect(hits, isEmpty);
  });
}
