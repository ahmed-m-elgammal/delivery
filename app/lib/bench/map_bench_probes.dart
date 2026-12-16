import 'dart:convert';

import 'package:location/location.dart';

import 'map_bench.dart';

/// The style read and parse on their own. It is expected to be small: the
/// number is here to rule the style out, not to explain anything.
Future<void> probeStyle() async {
  // Twice, and both times logged: MapTheme.load memoises per language, so a
  // single number cannot say whether it measured the read and the parse or a
  // cache hit. The second reading is the hit, and the first is the read.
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

/// The plain open alone, first and only network call in its process.
///
/// This is the number comparable with the published `MAPBENCH_OPEN`: the same
/// call the picker makes, with nothing before it that could warm the name.
Future<void> probeOpen() async {
  if (benchTilesUrl.isEmpty) {
    log('MAPBENCH_ERROR MAP_TILES_URL is empty');
    log('MAPBENCH_DONE');
    return;
  }
  try {
    await benchPlainOpen(tilesUrl: benchTilesUrl, log: log);
  } on Object catch (error) {
    log('MAPBENCH_ERROR $error');
  }
  log('MAPBENCH_DONE');
}

/// The connection's phases and the counted open, in their own process.
///
/// Everything here is warm by construction and says so: the probe resolves the
/// name and handshakes before the counted open, so the figure is the shape of
/// the bill, not the picker's open.
Future<void> probeOpenPhases() async {
  if (benchTilesUrl.isEmpty) {
    log('MAPBENCH_ERROR MAP_TILES_URL is empty');
    log('MAPBENCH_DONE');
    return;
  }
  final centre = _centre();
  if (centre == null) return;
  try {
    await benchOpenPhases(tilesUrl: benchTilesUrl, centre: centre, log: log);
  } on Object catch (error) {
    log('MAPBENCH_ERROR $error');
  }
  log('MAPBENCH_DONE');
}

/// The plain open and then the phases, in one process.
///
/// One process on purpose: the bound this run exists for is the plain open
/// minus the warm round trip, and two processes would each pay their own
/// handshake. The open still comes first, so it is the number comparable with
/// the published one.
Future<void> probeOpenThenPhases() async {
  if (benchTilesUrl.isEmpty) {
    log('MAPBENCH_ERROR MAP_TILES_URL is empty');
    log('MAPBENCH_DONE');
    return;
  }
  final centre = _centre();
  if (centre == null) return;
  try {
    await benchPlainOpenThenPhases(
      tilesUrl: benchTilesUrl,
      centre: centre,
      log: log,
    );
  } on Object catch (error) {
    log('MAPBENCH_ERROR $error');
  }
  log('MAPBENCH_DONE');
}

/// The point this run measures, or null with the reason logged. A probe that
/// ran without one would fetch the tiles of a place nobody chose.
LocationFix? _centre() {
  final centre = benchCentre;
  if (centre == null) {
    log('MAPBENCH_ERROR MAP_BENCH_CENTRE is empty or not "lat,lon"');
    log('MAPBENCH_DONE');
  }
  return centre;
}

/// The tiles the first screen needs, in its own run (see [benchMode]).
Future<void> probeTiles() async {
  if (benchTilesUrl.isEmpty) {
    log('MAPBENCH_ERROR MAP_TILES_URL is empty');
    log('MAPBENCH_DONE');
    return;
  }
  final centre = _centre();
  if (centre == null) return;
  try {
    final run = await benchTiles(tilesUrl: benchTilesUrl, centre: centre);
    log('MAPBENCH_OPEN {"ms":${run.openMs}}');
    for (final sample in run.tiles) {
      log('MAPBENCH_TILE ${jsonEncode(sample.toJson())}');
    }
  } on Object catch (error) {
    log('MAPBENCH_ERROR $error');
  }
  log('MAPBENCH_DONE');
}
