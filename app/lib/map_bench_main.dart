import 'dart:async';
import 'dart:convert';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// A check build for the map's performance, never shipped. It opens the real
/// picker (same screen, same style read, same font, same tile provider) and
/// prints what it measured to the log, so tools/map_bench.sh can read a number
/// back and nothing has to be eyeballed.
///
/// Build it in profile mode: a release build reports no frame timings, and a
/// debug build is slow enough to measure itself.
const _locale = String.fromEnvironment('MAP_BENCH_LOCALE', defaultValue: 'ar');

/// `frames` measures the picker on screen. `tiles` fetches the same tiles with
/// no map on screen, so tile time and frame time are never the same run: a warm
/// edge cache from one would flatter the other.
const _mode = String.fromEnvironment('MAP_BENCH_MODE', defaultValue: 'frames');

/// How long to keep recording after the first paint settles, which is where the
/// script's pan and tap land.
const _tailMs = int.fromEnvironment('MAP_BENCH_TAIL_MS', defaultValue: 8000);

const _tilesUrl = String.fromEnvironment('MAP_TILES_URL');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final bench = MapBench(frames: _mode == 'frames')..start();
  SchedulerBinding.instance.addTimingsCallback(bench.onTimings);
  runApp(_BenchApp(bench: bench));
}

/// Collects frame timings and prints them as lines a script can read.
///
/// One line per frame rather than an average: an average hides the jank that is
/// the whole question. `startup` frames are the ones before the screen went
/// quiet for 700 ms, `interaction` frames are the ones after it, when the script
/// panned and tapped.
class MapBench {
  MapBench({required this.frames});

  final bool frames;
  final Stopwatch clock = Stopwatch();
  final List<FrameRow> rows = <FrameRow>[];

  int startupFrames = 0;
  int? firstFrameMs;
  int? readyMs;
  int? lastFrameMs;
  bool _ready = false;
  bool _dumped = false;
  Timer? _poll;

  void start() {
    clock.start();
    _poll = Timer.periodic(const Duration(milliseconds: 150), _tick);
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
        ),
      );
    }
  }

  void _tick(Timer _) {
    if (!frames || _ready || rows.isEmpty) return;
    final now = clock.elapsedMilliseconds;
    final quiet = now - (lastFrameMs ?? now);
    if (quiet < 700 || now < 2500) return;
    _ready = true;
    readyMs = now;
    startupFrames = rows.length;
    log('MAPBENCH_READY $now');
    Timer(const Duration(milliseconds: _tailMs), dump);
  }

  /// The numbers the overlay shows, so a phone with no cable can be read too.
  ({int p50, int p95, int worst, int n}) startupRaster() => _percentiles(<int>[
    for (final row in rows.take(startupFrames)) row.rasterUs,
  ]);

  ({int p50, int p95, int worst, int n}) startupSpan() => _percentiles(<int>[
    for (final row in rows.take(startupFrames)) row.spanUs,
  ]);

  void dump() {
    if (_dumped) return;
    _dumped = true;
    _poll?.cancel();
    log(
      'MAPBENCH_META ${jsonEncode(<String, Object?>{'mode': _mode, 'locale': _locale, 'tail_ms': _tailMs, 'frames': rows.length, 'startup_frames': startupFrames, 'first_frame_ms': firstFrameMs, 'ready_ms': readyMs})}',
    );
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final phase = i < startupFrames ? 'startup' : 'interaction';
      log(
        'MAPBENCH_FRAME $i ${row.startUs} ${row.buildUs} '
        '${row.rasterUs} ${row.spanUs} $phase',
      );
    }
    log('MAPBENCH_SUMMARY ${jsonEncode(_summary())}');
    log('MAPBENCH_DONE');
  }

  Map<String, Object?> _summary() => <String, Object?>{
    'startup': <String, Object?>{
      'build': _statsOf(startupFrames, (row) => row.buildUs),
      'raster': _statsOf(startupFrames, (row) => row.rasterUs),
      'span': _statsOf(startupFrames, (row) => row.spanUs),
    },
    'interaction': <String, Object?>{
      'build': _statsOf(null, (row) => row.buildUs),
      'raster': _statsOf(null, (row) => row.rasterUs),
      'span': _statsOf(null, (row) => row.spanUs),
    },
  };

  Map<String, Object?> _statsOf(int? upto, int Function(FrameRow) pick) {
    final from = upto ?? startupFrames;
    return _stats(<int>[for (final row in rows.skip(from)) pick(row)]);
  }

  /// Times the style read and parse on their own, which is the app-side half of
  /// the gap between the archive opening and the first tile being asked for.
  Future<void> probeStyle() async {
    final watch = Stopwatch()..start();
    try {
      await MapTheme.load(_locale);
    } on Object catch (error) {
      log('MAPBENCH_ERROR $error');
    }
    watch.stop();
    log('MAPBENCH_STYLE {"ms":${watch.elapsedMilliseconds}}');
    log('MAPBENCH_DONE');
  }

  /// Fetches the tiles the first screen needs, in its own run (see [_mode]).
  Future<void> probeTiles() async {
    if (_tilesUrl.isEmpty) {
      log('MAPBENCH_ERROR MAP_TILES_URL is empty');
      log('MAPBENCH_DONE');
      return;
    }
    try {
      final samples = await benchTiles(tilesUrl: _tilesUrl, centre: launchCity);
      for (final sample in samples) {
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
  });

  final int startUs;
  final int buildUs;
  final int rasterUs;
  final int spanUs;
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

class _BenchApp extends StatelessWidget {
  const _BenchApp({required this.bench});

  final MapBench bench;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: Locale(_locale),
      localizationsDelegates: const [
        ...CartLocalizations.localizationsDelegates,
        ...LocationLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CartLocalizations.supportedLocales,
      home: _mode == 'frames'
          ? Stack(
              children: [
                const PinPickerScreen(locationService: _NoFix()),
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  child: _Readout(bench: bench),
                ),
              ],
            )
          : _ProbeRun(
              run: _mode == 'style' ? bench.probeStyle : bench.probeTiles,
            ),
    );
  }
}

/// The tile and style modes draw no map, so the probe measures one thing at a
/// time and nothing else is running behind it.
class _ProbeRun extends StatefulWidget {
  const _ProbeRun({required this.run});

  final Future<void> Function() run;

  @override
  State<_ProbeRun> createState() => _ProbeRunState();
}

class _ProbeRunState extends State<_ProbeRun> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(widget.run());
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// Numbers only, on purpose: this is a check build, and a screenshot of it is
/// the one readout that needs no cable. The doc says which number is which.
class _Readout extends StatefulWidget {
  const _Readout({required this.bench});

  final MapBench bench;

  @override
  State<_Readout> createState() => _ReadoutState();
}

class _ReadoutState extends State<_Readout> {
  late final Timer _timer = Timer.periodic(const Duration(milliseconds: 400), (
    _,
  ) {
    if (mounted) setState(() {});
  });

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final raster = widget.bench.startupRaster();
    final span = widget.bench.startupSpan();
    final a = '${raster.p50} ${raster.p95} ${raster.worst}';
    final b = '${span.p50} ${span.p95} ${span.worst}';
    final c = '${raster.n}';
    return Text('$a\n$b\n$c');
  }
}

/// The check build has no device permission flow; the map and its numbers are
/// what it is here for.
class _NoFix implements LocationService {
  const _NoFix();

  @override
  Future<LocationFix?> currentFix() async => null;
}
