import 'dart:async';
import 'dart:io';

import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:flutter/scheduler.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

import 'bench/map_bench.dart';
import 'bench/map_bench_probes.dart';

/// The rate relay the shaped boot runs behind, as `host:port`. Empty in every
/// other run, so nothing about the baseline depends on a proxy being up.
const benchProxy = String.fromEnvironment('MAP_BENCH_PROXY');

/// 'off' runs the map with the draw watch disabled, for the published frame
/// numbers. Anything else leaves it on, which is what the app ships.
const benchProbe = String.fromEnvironment('MAP_BENCH_PROBE', defaultValue: 'on');

/// A check build for the map's performance, never shipped. It opens the real
/// picker (same screen, same style read, same font, same tile provider) and
/// prints what it measured to the log, so tools/map_bench.sh can read a number
/// back and nothing has to be eyeballed.
///
/// Build it in profile mode: a release build reports no frame timings, and a
/// debug build is slow enough to measure itself.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // dart:io's HttpClient does not consult the system proxy on its own: it only
  // uses `findProxy`, and the emulator's -http-proxy sets the Android system
  // proxy. Without this the tiles sail straight past the relay and the shaped
  // row is a delay-only row wearing a rate label. Check build only.
  if (benchProxy.isNotEmpty) HttpOverrides.global = _BenchProxy(benchProxy);
  // The frame table that gets published comes from a run with the draw watch
  // off: the readback lands inside the frame window it measures. The bench
  // prints which shape it ran so a row can never be quoted without it.
  MapTileLog.probeEnabled = benchProbe != 'off';
  // Which shape this run is, in the log: a frame number must never be quoted
  // without the reader being able to see whether the draw watch was reading
  // pixels inside the window it measures.
  log('MAPBENCH_SHAPE mode=$benchMode probe=$benchProbe');
  final bench = MapBench(frames: benchMode == 'frames');
  // Every tile the map asks for, so a byte range in the worker's log can be
  // tied back to the tile id that asked for it: PMTiles stores identical tiles
  // once, so a repeated range alone does not prove a repeated tile.
  // The frame the request went out on travels with it: `t` is the scheduler's
  // own stamp for the frame in progress, so two requests that share a value
  // were asked for on the same frame and a rising value is the frame loop
  // pacing them. `n` counts the frames the bench has been told about, which
  // arrives in batches, so it is the coarse half of the same fact.
  // `f` is the newest frame the bench has been told about, which arrives in
  // batches: it can say a frame was reported between two requests and nothing
  // finer. `n` counts them.
  MapTileLog.tap = (z, x, y) => log(
    'MAPTILES $z/$x/$y f=${bench.rows.isEmpty ? 0 : bench.rows.last.startUs}'
    ' n=${bench.rows.length}',
  );
  // And when each one came back, on the same clock as READY and the frames:
  // the honest number for a bad link is the time from process start to the last
  // tile of the first screen arriving, and that cannot be read off the paint.
  // The two ends of what a user on a slow link sees: the map replacing the
  // spinner, and the first tile being drawn.
  MapTileLog.spinner = bench.markSpinner;
  MapTileLog.mapShown = bench.markMapShown;
  // Every named point on the picker's own path, on the bench's clock: the
  // archive open and the style read each mark their start and their end, so
  // the window MAPSHOWN closes can be split instead of reported as one number.
  MapTileLog.mark = bench.mark;
  // The indicator's own life, enter and leave. Without these the only way to
  // say whether it ever cleared was a screenshot taken at an unknown moment,
  // and on a warm start nothing else in the log moves at all.
  MapTileLog.indicatorShown = (where) => log(
      'MAPBENCH_INDICATOR enter $where ${bench.clock.elapsedMilliseconds}');
  MapTileLog.indicatorGone = (where) => log(
      'MAPBENCH_INDICATOR gone $where ${bench.clock.elapsedMilliseconds}');
  // A hook that threw is a failed run, not a quiet one: the script already
  // fails on MAPBENCH_ERROR.
  MapTileLog.failure = (what) => log('MAPBENCH_ERROR hook $what');
  // Every reading of how much of the map's band is still background, so the
  // threshold that clears the indicator is judged from data: a blank band at
  // the start of a cold run, a quick drop on a fast one, and the same drop on a
  // warm start where the provider is never called.
  // share, then what the readback cost: against a 26 to 40 ms raster on this
  // emulator, the probe either is a rounding error or it is a tax on the frame
  // budget, and the line has to say which.
  // Both shares, because neither one is the whole story: the placeholder share
  // moves as soon as anything but land paints, and the grid share falls as tiles
  // cover the grid whatever they draw.
  MapTileLog.bandRead = (placeholder, grid, probeMs) => log(
      'MAPBENCH_DRAWPROBE ${bench.clock.elapsedMilliseconds} '
      'placeholder=${placeholder.toStringAsFixed(3)} '
      'grid=${grid.toStringAsFixed(3)} $probeMs');
  // Whether the camera is still moving, and whether the map's own size is still
  // growing, through the stall and the trickle: either would explain one new
  // tile per rebuild without the loader being involved.
  MapTileLog.camera = (lat, lng, zoom, gesture) => log(
      'MAPBENCH_CAMERA ${bench.clock.elapsedMilliseconds} '
      '${lat.toStringAsFixed(6)} ${lng.toStringAsFixed(6)} '
      '${zoom.toStringAsFixed(2)} ${gesture ? 1 : 0}');
  MapTileLog.mapSize = (width, height) => log(
      'MAPBENCH_MAPSIZE ${bench.clock.elapsedMilliseconds} '
      '${width.toStringAsFixed(1)}x${height.toStringAsFixed(1)}');
  MapTileLog.arrived = (z, x, y) =>
      log('MAPTILEARRIVED ${bench.clock.elapsedMilliseconds} $z/$x/$y');
  bench.start();
  SchedulerBinding.instance.addTimingsCallback(bench.onTimings);
  runApp(_BenchApp(bench: bench));
}

class _BenchApp extends StatelessWidget {
  const _BenchApp({required this.bench});

  final MapBench bench;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: Locale(benchLocale),
      localizationsDelegates: const [
        ...CartLocalizations.localizationsDelegates,
        ...LocationLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CartLocalizations.supportedLocales,
      home: benchMode == 'frames'
          ? RepaintBoundary(
              key: bench.boundaryKey,
              child: Stack(
                children: [
                  const PinPickerScreen(locationService: _NoFix()),
                  // Below the app bar, not over it: this readout sits on the
                  // screen's own title at top 8, and the point of the corner
                  // is that Ali reads it and quotes it back.
                  PositionedDirectional(
                    top: MediaQuery.paddingOf(context).top + kToolbarHeight + 8,
                    start: 8,
                    child: _Readout(bench: bench),
                  ),
                ],
              ),
            )
          : _ProbeRun(
              run: benchMode == 'style'
                  ? probeStyle
                  : benchMode == 'open'
                  ? probeOpen
                  : benchMode == 'open-phases'
                  ? probeOpenPhases
                  : benchMode == 'open-then-phases'
                  ? probeOpenThenPhases
                  : probeTiles,
            ),
    );
  }
}

/// The style and tile modes draw no map, so one thing is measured at a time and
/// nothing else is running behind it.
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
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Started here, not as a `late final` with an initializer: that is only
    // created on first read, and the only read was the cancel in dispose, so
    // the timer never existed and the corner showed its first paint forever.
    //
    // It rebuilds only once the map is up. Before that, a rebuild every 400 ms
    // would keep the screen from ever going quiet, quiet is what ends the
    // startup window, and the bench would never reach READY.
    // One rebuild, then stop. The startup numbers are final the moment READY
    // is set, and a periodic rebuild would be a frame the app did not ask for:
    // the interaction window starts at READY, so a timer ticking there would
    // put its own frames inside the measurement.
    _timer = Timer.periodic(AppDuration.optionalRead, (timer) {
      if (!mounted || widget.bench.readyMs == null) return;
      timer.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final raster = widget.bench.startupRaster();
    final span = widget.bench.startupSpan();
    // milliseconds, one decimal, because that is the unit in the doc and in
    // every table; the raw values are microseconds and read as six digits on a
    // phone, which invites the wrong unit in a quote.
    String ms(int micros) => (micros / 1000).toStringAsFixed(1);
    final readout = StringBuffer()
      ..write('raster ${ms(raster.p50)} ${ms(raster.p95)} ${ms(raster.worst)}')
      ..writeCharCode(10)
      ..write('frame ${ms(span.p50)} ${ms(span.p95)} ${ms(span.worst)}')
      ..writeCharCode(10)
      ..write('n ${raster.n} of ${widget.bench.rows.length}');
    // Small and out of the way: the map underneath is what is being measured,
    // and a wall of large digits over it reads as a broken screen.
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Text(
        readout.toString(),
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}

/// The point the picker opens on in this build, as "lat,lon" from the run
/// (--dart-define=MAP_BENCH_CENTRE=...). The build names no place itself: a
/// frame table measured at a point written into the code would describe a
/// place the run never asked for.
const _centreText = String.fromEnvironment('MAP_BENCH_CENTRE');

/// The check build has no device permission flow; the map and its numbers are
/// what it is here for.
class _NoFix implements LocationService {
  const _NoFix();

  @override
  Future<LocationFix?> currentFix() async => null;

  /// The position a phone would already know, which here is the run's own
  /// point: the picker asks for it on open, exactly as it does on a phone.
  @override
  Future<LocationFix?> lastKnownFix() async =>
      LocationFix.tryParse(_centreText);
}

/// Points every dart:io HTTP client in the check build at the rate relay.
class _BenchProxy extends HttpOverrides {
  _BenchProxy(this.proxy);

  final String proxy;

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)..findProxy = ((Uri url) => 'PROXY $proxy');
}
