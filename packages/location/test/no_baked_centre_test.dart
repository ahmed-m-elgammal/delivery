import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// No place is baked into the app.
///
/// The map used to open on a coordinate written into the source (the launch
/// city), which is a place nobody chose: it ignored the service area setting,
/// the point the address already had and where the phone actually was. This is
/// the fence around that. The app and every package may build a point from a
/// device, a camera, a saved address or a run's own configuration; never from a
/// number in the source.
void main() {
  test('no source file writes a coordinate into a point', () {
    final root = _repoRoot();
    final sources = <File>[
      ..._dartFiles(Directory('${root.path}/app/lib')),
      for (final entry in Directory('${root.path}/packages').listSync())
        if (entry is Directory)
          ..._dartFiles(Directory('${entry.path}/lib')),
    ];
    // A scan that reads almost nothing passes for the wrong reason: the app and
    // the packages are hundreds of files, so a handful means the walk broke.
    expect(
      sources.length,
      greaterThan(100),
      reason: 'the scan found ${sources.length} sources, so it is not reading '
          'the tree it is meant to guard',
    );

    final literal = RegExp(r'LocationFix\(\s*latitude:\s*-?\d');
    final offenders = <String>[];
    for (final file in sources) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (literal.hasMatch(lines[i]) || lines[i].contains('launchCity')) {
          offenders.add('${file.path.replaceFirst(root.path, '')}:${i + 1}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'a place is written into the source: ${offenders.join(', ')}',
    );
  });
}

/// The repository root, found by walking up from the package this test runs in.
Directory _repoRoot() {
  var dir = Directory.current;
  for (var i = 0; i < 6; i++) {
    if (File('${dir.path}/AGENTS.md').existsSync()) return dir;
    dir = dir.parent;
  }
  fail('no AGENTS.md above ${Directory.current.path}');
}

Iterable<File> _dartFiles(Directory dir) => dir.existsSync()
    ? dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
    : const <File>[];
