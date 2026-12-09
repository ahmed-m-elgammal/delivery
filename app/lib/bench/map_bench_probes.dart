import 'dart:convert';

import 'package:location/location.dart';

import 'map_bench.dart';

/// The style read and parse on their own. It is expected to be small: the
/// number is here to rule the style out, not to explain anything.
Future<void> probeStyle() async {
  // Twice, and both times logged: MapTheme.load memoises per language, so a
  // single number cannot say whether it measured the read and the parse or a
  // cache hit. If the first is slow and the second fast, the cache is warm and
  // any single reading below the tester's 56 to 61 ms was a hit.
  final first = Stopwatch()..start();
  try {
    await MapTheme.load(benchLocale);
  } on Object catch (error) {
    log('MAPBENCH_ERROR $error');
  }
  first.stop();
  final second = Stopwatch()..start();
  try {
    await MapTheme.load(benchLocale);
  } on Object catch (error) {
    log('MAPBENCH_ERROR $error');
  }
  second.stop();
  log(
    'MAPBENCH_STYLE {"ms":${first.elapsedMilliseconds},'
    '"second_ms":${second.elapsedMilliseconds}}',
  );
  log('MAPBENCH_DONE');
}

/// The archive open's bill, in its own run (see [benchMode]).
///
/// [benchOpen] measures the phases of a cold connection, the plain open the
/// picker makes, the same phases again on a warm connection, and the open
/// through a client that counts its requests. One number for the open cannot
/// say whether it is the worker or the connection, which is the whole
/// question on a delayed link.
Future<void> probeOpen() async {
  if (benchTilesUrl.isEmpty) {
    log('MAPBENCH_ERROR MAP_TILES_URL is empty');
    log('MAPBENCH_DONE');
    return;
  }
  try {
    await benchOpen(tilesUrl: benchTilesUrl, log: log);
  } on Object catch (error) {
    log('MAPBENCH_ERROR $error');
  }
  log('MAPBENCH_DONE');
}

/// The tiles the first screen needs, in its own run (see [benchMode]).
Future<void> probeTiles() async {
  if (benchTilesUrl.isEmpty) {
    log('MAPBENCH_ERROR MAP_TILES_URL is empty');
    log('MAPBENCH_DONE');
    return;
  }
  try {
    final run = await benchTiles(tilesUrl: benchTilesUrl, centre: launchCity);
    log('MAPBENCH_OPEN {"ms":${run.openMs}}');
    for (final sample in run.tiles) {
      log('MAPBENCH_TILE ${jsonEncode(sample.toJson())}');
    }
  } on Object catch (error) {
    log('MAPBENCH_ERROR $error');
  }
  log('MAPBENCH_DONE');
}
