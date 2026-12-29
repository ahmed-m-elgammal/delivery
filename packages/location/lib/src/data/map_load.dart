import 'dart:async';

import 'package:core/core.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../domain/map_coverage.dart';
import 'map_startup.dart';
import 'map_tile_feed.dart';

/// An opened archive: the tiles the layer draws from, and the one call that
/// gives its connection back.
///
/// The close travels with the provider rather than being read off it because
/// `fromSource` builds its own HTTP client and nothing else closes it. A retry
/// that replaced the provider without closing it leaked one client per tap, on
/// the one path a customer hits when the connection is bad, and a test with no
/// way to count those calls could not see it.
class MapArchive {
  const MapArchive({
    required this.provider,
    required this.close,
    this.coverage,
  });

  final VectorTileProvider provider;

  /// Closes the archive's own HTTP client. Idempotent enough for a retry.
  final Future<void> Function() close;

  /// The area the file has tiles for, or null when its header does not say.
  ///
  /// The file is a regional extract, so a point outside this box has no map
  /// behind it however good the connection is. A screen reads it to say that,
  /// rather than leaving an empty grid and calling it a map.
  final MapCoverage? coverage;

  /// The real archive: the picker's open, with the client it must give back.
  static Future<MapArchive> open(String url) async {
    final provider = await PmTilesVectorTileProvider.fromSource(url);
    final header = provider.archive.header;
    return MapArchive(
      provider: provider,
      close: provider.archive.close,
      // a header that wrote no bounds is not a file that covers nothing
      coverage: MapCoverage.fromHeader(
        minLat: header.minPosition.latitude,
        minLon: header.minPosition.longitude,
        maxLat: header.maxPosition.latitude,
        maxLon: header.maxPosition.longitude,
      ),
    );
  }
}

/// Opens the archive for a URL. The app's own open, or a test's.
typedef MapArchiveOpen = Future<MapArchive> Function(String url);

/// Reads the style for a language, with the colour it paints before tiles.
typedef MapStyleRead =
    Future<({vtr.Theme theme, int? placeholderRgb})> Function(String language);

/// The ways the map can fail to appear, as one state the screen can say.
///
/// [archive] is the open throwing or not coming back inside its bound;
/// [style] is the style read failing; [tiles] is a first screen whose every
/// request settled with nothing drawn.
enum MapFailure { archive, style, tiles }

/// What the map screen loads, and whether it failed.
///
/// The archive, the style and the tile feed live here rather than in the widget
/// for one reason: this is the part that fails, and a failure path with no seam
/// is a failure path with no test. The open and the style read are injected, so
/// a test can hand this an open that throws, an open that never comes back, a
/// style that fails, and a retry that has to close what it replaced.
///
/// Nothing here touches Flutter: it reports movement through [onChanged] and
/// the widget decides what a rebuild looks like.
class MapLoad {
  MapLoad({
    required MapArchiveOpen open,
    required MapStyleRead readStyle,
    Duration bound = AppDuration.mapOpenBound,
  }) : _open = open,
       _readStyle = readStyle,
       _bound = bound {
    feed.onChanged = (_, _) => onChanged?.call();
  }

  final MapArchiveOpen _open;
  final MapStyleRead _readStyle;
  final Duration _bound;

  /// Requests in flight and what came back, as the layer sees them.
  final MapTileFeed feed = MapTileFeed();

  /// Called whenever something a build reads has moved.
  void Function()? onChanged;

  Future<MapArchive>? _opening;
  MapCoverage? _coverage;
  ({vtr.Theme theme, int? placeholderRgb})? _style;
  String? _language;
  MapFailure? _failure;
  Timer? _boundTimer;

  /// The open in flight or finished, or null before it starts and after a
  /// close.
  Future<MapArchive>? get opening => _opening;

  /// The area the open archive has tiles for, or null while it is still opening
  /// and when its header states no bounds.
  ///
  /// Both nulls mean the same thing to a screen - nothing to refuse a point on
  /// - which is why one nullable field answers for both. A file that did not
  /// say where it ends must still draw every point handed to it.
  MapCoverage? get coverage => _coverage;

  vtr.Theme? get theme => _style?.theme;

  /// The style's own background colour: what the map shows before a tile is
  /// drawn, and the reference the draw watch reads its pixels against.
  int? get placeholderRgb => _style?.placeholderRgb;

  /// The language whose style is in hand, so a second read of the same one is
  /// skipped and a failed read is never remembered as a finished one.
  String? get language => _language;

  /// Why the map cannot be drawn, tiles included, or null when it can.
  MapFailure? get shown =>
      _failure ?? (feed.tilesFailed ? MapFailure.tiles : null);

  /// Whether the map cannot be drawn at all: the caller draws its pin over
  /// this, and a pin in the middle of a failure notice reads as a point on a
  /// map that is not there.
  bool get broken => shown != null;

  /// Opens the archive, with a bound on it.
  ///
  /// The open is a network read, and a network read can hang: nothing else on
  /// the screen times it. The bound is what turns a request that never came
  /// back into the same notice a failed one gets.
  void open(String url) {
    if (url.isEmpty) return;
    final opening = MapStartup.track('archive', _open(url));
    _opening = opening;
    _boundTimer?.cancel();
    _boundTimer = Timer(_bound, () {
      if (_failure != null) return;
      _failure = MapFailure.archive;
      onChanged?.call();
    });
    opening
        .then(
          (archive) {
            _boundTimer?.cancel();
            // the box the file states, kept for the screens that have to know
            // where its tiles stop. A superseded open must not answer for the
            // one that replaced it.
            if (identical(_opening, opening)) _coverage = archive.coverage;
            // A success that lands after the bound fired is still a map: the notice
            // said it did not arrive and it did. Clearing it here is the difference
            // between a map that shows up late and a map that stays behind a notice
            // until the customer taps Try again.
            if (_failure == MapFailure.archive) {
              _failure = null;
              onChanged?.call();
            }
          },
          onError: (Object _) {
            _boundTimer?.cancel();
            _failure = MapFailure.archive;
            onChanged?.call();
          },
        )
        .ignore();
  }

  /// Reads the style for [language], and says so when it cannot.
  void readStyle(String language) {
    if (language == _language) return;
    MapStartup.track('style', _readStyle(language))
        .then(
          (style) {
            _style = style;
            _language = language;
            if (_failure == MapFailure.style) _failure = null;
            onChanged?.call();
          },
          onError: (Object _) {
            // the language is remembered only once its style is in hand: remembering
            // it here would make a failed read look like a finished one, and the map
            // would keep the spinner for good
            _language = null;
            _failure = MapFailure.style;
            onChanged?.call();
          },
        )
        .ignore();
  }

  /// Opens the archive and reads the style again, from the failure notice.
  ///
  /// Both, not one: the notice does not say which of them failed, and a retry
  /// that re-read only the one that did would leave the other stale. The feed
  /// starts from zero so the spinner and the notice are decided on the new
  /// attempt rather than on the old one's counts.
  void retry(String url, String language) {
    if (url.isEmpty) return;
    _failure = null;
    _style = null;
    _language = null;
    feed.reset();
    // Before the next open, not after: the archive being replaced holds an HTTP
    // client of its own, and on a bad connection a customer taps this twice.
    _closeArchive();
    open(url);
    readStyle(language);
    onChanged?.call();
  }

  /// Stops the bound and closes the archive: the screen is going away.
  void close() {
    _boundTimer?.cancel();
    _boundTimer = null;
    feed.onChanged = null;
    onChanged = null;
    _closeArchive();
  }

  /// Closes the archive behind the current open and forgets it.
  ///
  /// Waits for the open first: an open still in flight has no archive to close
  /// yet, and dropping it would leave its client open with nothing holding the
  /// reference.
  void _closeArchive() {
    final replaced = _opening;
    _opening = null;
    _coverage = null;
    if (replaced == null) return;
    replaced
        .then((archive) => archive.close(), onError: (Object _) {})
        .ignore();
  }
}
