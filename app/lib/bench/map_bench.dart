import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:location/location.dart';

import 'map_bench_frame_row.dart';
import 'map_paint_probe.dart';

/// The language the map is built in. A switch would re-theme the map too, and
/// no customer's first open is a switch.
const benchLocale = String.fromEnvironment(
  'MAP_BENCH_LOCALE',
  defaultValue: 'ar',
);

/// `frames` measures the picker on screen. `style` times the style read and
/// parse alone. `tiles` fetches the same tiles with no map on screen. Each is
/// its own run, so a warm cache from one cannot flatter another.
const benchMode = String.fromEnvironment(
  'MAP_BENCH_MODE',
  defaultValue: 'frames',
);

/// How long to keep recording after the map is up, which is where the script's
/// pans and tap land.
const benchTailMs = int.fromEnvironment(
  'MAP_BENCH_TAIL_MS',
  defaultValue: 8000,
);

const benchTilesUrl = String.fromEnvironment('MAP_TILES_URL');

/// The earliest a paint probe runs, and the floor on the gap between them.
const benchFirstProbeMs = 800;

/// Collects frame timings and prints them as lines a script can read.
///
/// One line per frame rather than an average: an average hides the jank that is
/// the whole question. `startup` frames are the ones before the map had painted
/// and the screen went quiet, `interaction` frames are the ones after it, when
/// the script panned and tapped.
///
/// "Quiet" alone is not enough to call the map drawn: once the style is in, the
/// map widget paints nothing until a tile lands, so on a slow link the app goes
/// idle with an empty map on screen and a quiet-only rule would close the
/// startup window early and count the tile frames as interaction. So the app
/// looks at its own pixels before it says the map is up, and says what it saw.
class MapBench {
  MapBench({required this.frames});

  /// Set in `frames` mode: only then does a settle matter.
  final bool frames;

  /// The whole screen, so the pixel check can look at the map's own band.
  final GlobalKey boundaryKey = GlobalKey();

  late final PaintProbe paintProbe = PaintProbe(boundaryKey);

  final Stopwatch clock = Stopwatch();
  final List<FrameRow> rows = <FrameRow>[];

  int startupFrames = 0;
  int? firstFrameMs;
  /// When the picker replaced its spinner with the map, and when it showed a
  /// spinner. The window a user on a slow link sees is from the first to the
  /// first tile, and neither end is the bench's own ready signal.
  int? mapShownMs;
  int? spinnerMs;
  bool _spinnerLogged = false;
  bool _mapShownLogged = false;
  int? readyMs;
  int? lastFrameMs;
  /// The newest frame's own build-start stamp, in microseconds. The frame log
  /// arrives in batches, so this is the identity of the frame that was last
  /// reported: two tile requests that carry the same value went out with the
  /// same newest frame, and a rising value is the frame loop moving.
  int lastFrameUs = 0;
  int? _lastProbeMs;
  int _probeReadMs = 0;
  int distinctColors = 0;
  double offModal = 0;
  double? blankShare;
  int probes = 0;
  // Coverage at both ends of the interaction window: the probe that confirmed
  // the paint (which is the moment the window opens) and one taken after the
  // last recorded frame. On a throttled run the map is emptier than on a fast
  // one, so a row that quotes frame times without this invites the reading that
  // the slow link was the faster map.
  int readyColors = 0;
  double readyOffModal = 0;
  int readyProbeMs = 0;
  double? readyBlank;
  double? endBlank;
  int endColors = 0;
  double endOffModal = 0;
  int endProbeMs = 0;
  /// Frames recorded before the closing probe. The probe blocks the raster
  /// thread, so anything it delays is not a measurement of the app.
  int endFrames = 0;
  bool mapPainted = false;
  bool _ready = false;
  bool _probing = false;
  bool _dumped = false;
  Timer? _poll;

  /// The picker showed a spinner instead of the map.
  void markSpinner() {
    if (!frames || _spinnerLogged) return;
    _spinnerLogged = true;
    spinnerMs = clock.elapsedMilliseconds;
    log('MAPBENCH_SPINNER ${spinnerMs!}');
  }

  /// The picker replaced its spinner with the map, with or without tiles.
  void markMapShown() {
    if (!frames || _mapShownLogged) return;
    _mapShownLogged = true;
    mapShownMs = clock.elapsedMilliseconds;
    log('MAPBENCH_MAPSHOWN ${mapShownMs!}');
  }

  void start() {
    clock.start();
    // the app's own tick token, so the bench keeps to the same durations as
    // the rest of the app (and the size/duration gate stays meaningful)
    _poll = Timer.periodic(AppDuration.short, (_) => _tick());
  }

  void onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      final now = clock.elapsedMilliseconds;
      firstFrameMs ??= now;
      lastFrameMs = now;
      lastFrameUs = timing.timestampInMicroseconds(FramePhase.buildStart);
      rows.add(
        FrameRow(
          startUs: timing.timestampInMicroseconds(FramePhase.buildStart),
          buildUs: timing.buildDuration.inMicroseconds,
          rasterUs: timing.rasterDuration.inMicroseconds,
          spanUs: timing.totalSpan.inMicroseconds,
          atMs: now,
        ),
      );
    }
  }

  Future<void> _tick() async {
    if (!frames || rows.isEmpty) return;
    final now = clock.elapsedMilliseconds;
    if (_ready) {
      // the tail is counted in ticks, not in a second timer: one duration in
      // this file is easier to reason about than two
      if (!_dumped && now - (readyMs ?? now) >= benchTailMs) unawaited(dump());
      return;
    }
    // READY means "the map painted", not "the screen stopped moving". The old
    // rule would not even look until the app had gone 700 ms without a frame,
    // and it had a 2.5 s floor. Both pushed READY later for a run that kept
    // drawing, which is backwards: a warm cache decoding tiles off disk draws
    // longer than a cold one that waits on the network, so the faster path
    // looked slower. It also hid any map that painted before 2.5 s.
    if (now < benchFirstProbeMs) return;
    // The probe is the only work this bench does to the isolate whose frames
    // are the measurement, so it keeps to a small share of the window: it waits
    // twice its own last cost, and never less than the floor. It stops for good
    // the first time it sees a paint, and its cost is printed with the result.
    final gap = math.max(benchFirstProbeMs, _probeReadMs * 2);
    if (now - (_lastProbeMs ?? 0) < gap) return;
    // One clock. The moment worth reporting is when the probe started looking,
    // not when it finished: the probe is a full readback of the boundary and on
    // software GL it took 0.6 to 1.5 s, so a timestamp taken after it put
    // READY and PROBE 900 ms apart on runs that differed by less than that. The
    // cost is printed beside the start so the bench's own share of the window
    // is visible instead of folded into the app's.
    // One probe at a time. A probe is a readback that takes 2 s on software GL,
    // and the tick timer keeps firing while it is in flight: without this guard
    // two ticks run probes at once, READY fires more than once, and the phase
    // split is decided by whichever probe came back last.
    if (_probing) return;
    _probing = true;
    final probeStart = now;
    _lastProbeMs = probeStart;
    try {
      await _look(probeStart);
    } finally {
      _probing = false;
    }
    // No cap: a map that takes a minute to paint on a bad link is the answer,
    // not a broken run. If it never paints, the script's own wait fails and
    // says so.
    if (!mapPainted || _ready) return;
    _ready = true;
    // After the await, not before it: the map was confirmed painted when the
    // probe came back, and the probe is the bench's own work, so a number taken
    // before it would claim a paint the bench had not seen yet. The probe's
    // start is in its own line, so both are on the record and neither is
    // implied by the other.
    readyMs = clock.elapsedMilliseconds;
    startupFrames = rows.length;
    // the probe that just came back is the coverage the interaction window
    // opens on
    readyColors = distinctColors;
    readyOffModal = offModal;
    readyProbeMs = _probeReadMs;
    readyBlank = blankShare;
    log('MAPBENCH_READY $readyMs probes=$probes');
  }

  Future<void> _look(int probeStart) async {
    final reading = await paintProbe.read();
    if (reading == null) return;
    distinctColors = reading.colors;
    offModal = reading.offModal;
    mapPainted = reading.painted;
    blankShare = reading.blankShare;
    probes++;
    _probeReadMs = clock.elapsedMilliseconds - probeStart;
    // Every probe, not only the one that first saw paint: a probe blocks the
    // raster thread for up to two seconds, so the window it occupied has to be
    // in the log for the frames inside it to be identified later.
    // start, cost, colours, off-modal share, painted. The start is on the same
    // clock as MAPBENCH_READY and the frame lines.
    log(
      'MAPBENCH_PROBE $probeStart $_probeReadMs $distinctColors '
      '${offModal.toStringAsFixed(3)} $mapPainted',
    );
  }

  /// The numbers the overlay shows, so a phone with no cable can be read too.
  ({int p50, int p95, int worst, int n}) startupRaster() => percentiles(<int>[
    for (final row in rows.take(startupFrames)) row.rasterUs,
  ]);

  ({int p50, int p95, int worst, int n}) startupSpan() => percentiles(<int>[
    for (final row in rows.take(startupFrames)) row.spanUs,
  ]);

  Future<void> dump() async {
    if (_dumped) return;
    _dumped = true;
    _poll?.cancel();
    // The interaction window is closed before the last probe, not after it: a
    // probe holds the raster thread for a second or more on software GL, so a
    // frame it delayed would otherwise be counted as the app's own work.
    endFrames = rows.length;
    final probeStart = clock.elapsedMilliseconds;
    if (frames && !_probing) {
      _probing = true;
      try {
        await _look(probeStart);
      } finally {
        _probing = false;
      }
      endColors = distinctColors;
      endOffModal = offModal;
      endProbeMs = _probeReadMs;
      endBlank = blankShare;
    }
    log(
      'MAPBENCH_COVERAGE ${jsonEncode(<String, Object?>{'ready': <String, Object?>{'colors': readyColors, 'off_modal': double.parse(readyOffModal.toStringAsFixed(3)), 'probe_ms': readyProbeMs, 'blank_share': rounded(readyBlank)}, 'end': <String, Object?>{'colors': endColors, 'off_modal': double.parse(endOffModal.toStringAsFixed(3)), 'probe_ms': endProbeMs, 'blank_share': rounded(endBlank)}, 'end_frames': endFrames, 'probe_at_ms': probeStart})}',
    );
    log(
      'MAPBENCH_META ${jsonEncode(<String, Object?>{'mode': benchMode, 'locale': benchLocale, 'tail_ms': benchTailMs, 'frames': endFrames, 'startup_frames': startupFrames, 'first_frame_ms': firstFrameMs, 'ready_ms': readyMs, 'probes': probes, 'map_painted': mapPainted, 'map_shown_ms': mapShownMs, 'spinner_ms': spinnerMs, 'distinct_colors': readyColors, 'off_modal': double.parse(readyOffModal.toStringAsFixed(3)), 'end_frames': endFrames})}',
    );
    for (var i = 0; i < endFrames; i++) {
      final row = rows[i];
      final phase = i < startupFrames ? 'startup' : 'interaction';
      log(
        'MAPBENCH_FRAME $i ${row.startUs} ${row.buildUs} '
        '${row.rasterUs} ${row.spanUs} $phase ${row.atMs}',
      );
    }
    log('MAPBENCH_SUMMARY ${jsonEncode(_summary())}');
    log('MAPBENCH_DONE');
  }

  Map<String, Object?> _summary() => <String, Object?>{
    'startup': <String, Object?>{
      'build': statsOf(0, startupFrames, (row) => row.buildUs),
      'raster': statsOf(0, startupFrames, (row) => row.rasterUs),
      'span': statsOf(0, startupFrames, (row) => row.spanUs),
    },
    'interaction': <String, Object?>{
      'build': statsOf(startupFrames, endFrames, (row) => row.buildUs),
      'raster': statsOf(startupFrames, endFrames, (row) => row.rasterUs),
      'span': statsOf(startupFrames, endFrames, (row) => row.spanUs),
    },
  };

  Map<String, Object?> statsOf(
    int from,
    int to,
    int Function(FrameRow) pick,
  ) => stats(<int>[
    for (final row in rows.skip(from).take(to - from)) pick(row),
  ]);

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
}

/// The one place this build writes a line. Profile builds print to logcat, which
/// is how tools/map_bench.sh reads a number back.
void log(String line) {
  // ignore: avoid_print
  print(line);
}
