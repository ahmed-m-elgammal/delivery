import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FramePhase, FrameTiming, ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:location/location.dart';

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

  final Stopwatch clock = Stopwatch();
  final List<FrameRow> rows = <FrameRow>[];

  int startupFrames = 0;
  int? firstFrameMs;
  int? readyMs;
  int? lastFrameMs;
  int? _lastProbeMs;
  int _probeReadMs = 0;
  int distinctColors = 0;
  double offModal = 0;
  int probes = 0;
  // Coverage at both ends of the interaction window: the probe that confirmed
  // the paint (which is the moment the window opens) and one taken after the
  // last recorded frame. On a throttled run the map is emptier than on a fast
  // one, so a row that quotes frame times without this invites the reading that
  // the slow link was the faster map.
  int readyColors = 0;
  double readyOffModal = 0;
  int readyProbeMs = 0;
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
    log('MAPBENCH_READY $readyMs probes=$probes');
  }

  /// Whether the map has painted anything, from the app's own pixels.
  ///
  /// It looks at the middle band of the screen, which is the map: the app bar
  /// and the confirm bar are outside it. A blank map is a flat colour plus the
  /// pin and the credit; a drawn one has roads, labels and land in it. Both
  /// numbers are printed, so the call can be checked rather than believed.
  Future<void> _look(int probeStart) async {
    final boundary = boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    // small on purpose: the probe is not allowed to cost what it measures
    final image = await boundary.toImage(pixelRatio: 0.15);
    final data = await image.toByteData(format: ImageByteFormat.rawRgba);
    final width = image.width;
    final height = image.height;
    image.dispose();
    if (data == null || width == 0 || height == 0) return;
    final bytes = data.buffer.asUint8List();
    final counts = <int, int>{};
    var total = 0;
    for (var y = (height * 0.25).round(); y < (height * 0.75).round(); y += 2) {
      for (var x = (width * 0.2).round(); x < (width * 0.8).round(); x += 2) {
        final i = (y * width + x) * 4;
        final key =
            (bytes[i] >> 4) << 8 |
            (bytes[i + 1] >> 4) << 4 |
            (bytes[i + 2] >> 4);
        counts[key] = (counts[key] ?? 0) + 1;
        total++;
      }
    }
    if (total == 0) return;
    distinctColors = counts.length;
    offModal = 1 - counts.values.reduce(math.max) / total;
    mapPainted = distinctColors >= 8 && offModal > 0.03;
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
  ({int p50, int p95, int worst, int n}) startupRaster() => _percentiles(<int>[
    for (final row in rows.take(startupFrames)) row.rasterUs,
  ]);

  ({int p50, int p95, int worst, int n}) startupSpan() => _percentiles(<int>[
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
    }
    log(
      'MAPBENCH_COVERAGE ${jsonEncode(<String, Object?>{'ready': <String, Object?>{'colors': readyColors, 'off_modal': double.parse(readyOffModal.toStringAsFixed(3)), 'probe_ms': readyProbeMs}, 'end': <String, Object?>{'colors': endColors, 'off_modal': double.parse(endOffModal.toStringAsFixed(3)), 'probe_ms': endProbeMs}, 'end_frames': endFrames, 'probe_at_ms': probeStart})}',
    );
    log(
      'MAPBENCH_META ${jsonEncode(<String, Object?>{'mode': benchMode, 'locale': benchLocale, 'tail_ms': benchTailMs, 'frames': endFrames, 'startup_frames': startupFrames, 'first_frame_ms': firstFrameMs, 'ready_ms': readyMs, 'probes': probes, 'map_painted': mapPainted, 'distinct_colors': readyColors, 'off_modal': double.parse(readyOffModal.toStringAsFixed(3)), 'end_frames': endFrames})}',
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
      'build': _statsOf(0, startupFrames, (row) => row.buildUs),
      'raster': _statsOf(0, startupFrames, (row) => row.rasterUs),
      'span': _statsOf(0, startupFrames, (row) => row.spanUs),
    },
    'interaction': <String, Object?>{
      'build': _statsOf(startupFrames, endFrames, (row) => row.buildUs),
      'raster': _statsOf(startupFrames, endFrames, (row) => row.rasterUs),
      'span': _statsOf(startupFrames, endFrames, (row) => row.spanUs),
    },
  };

  Map<String, Object?> _statsOf(
    int from,
    int to,
    int Function(FrameRow) pick,
  ) => _stats(<int>[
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

class FrameRow {
  const FrameRow({
    required this.startUs,
    required this.buildUs,
    required this.rasterUs,
    required this.spanUs,
    required this.atMs,
  });

  final int startUs;
  final int buildUs;
  final int rasterUs;
  final int spanUs;

  /// When this frame was recorded, on the bench's clock. A paint probe blocks
  /// the raster thread for up to two seconds on software GL, so a frame whose
  /// time falls inside a probe is a frame that waited on the bench and is not a
  /// clean measurement of the app.
  final int atMs;
}

({int p50, int p95, int worst, int n}) _percentiles(List<int> values) {
  if (values.isEmpty) return (p50: 0, p95: 0, worst: 0, n: 0);
  final sorted = <int>[...values]..sort();
  int at(double p) => sorted[((sorted.length - 1) * p).round()];
  return (p50: at(0.5), p95: at(0.95), worst: sorted.last, n: sorted.length);
}

Map<String, Object?> _stats(List<int> values) {
  final p = _percentiles(values);
  return <String, Object?>{
    'n': p.n,
    'p50_us': p.p50,
    'p95_us': p.p95,
    'worst_us': p.worst,
  };
}

/// The one place this build writes a line. Profile builds print to logcat, which
/// is how tools/map_bench.sh reads a number back.
void log(String line) {
  // ignore: avoid_print
  print(line);
}
