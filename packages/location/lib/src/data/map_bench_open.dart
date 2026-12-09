import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:http/http.dart' as http;
import 'package:pmtiles/pmtiles.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

import '../domain/launch_city.dart';
import '../domain/location_fix.dart';
import 'map_bench.dart';

/// The archive open's bill, measured instead of reasoned about.
///
/// The open is one HTTP range request for the header and the root directory
/// (pmtiles `fromReadAt` asks for exactly `readAt(0, 16384)`), and on a delayed
/// link it has measured 2.7 s. One request cannot cost five and a half delays,
/// but a cold connection can: a name lookup, a TCP handshake, a TLS handshake
/// and the request are each a round trip.
///
/// Two entry points, because a probe that runs before the thing it measures
/// warms it. Android's DNS cache is system-wide and the tile host is contacted
/// by every other scenario on the boot, so:
///
/// - [benchPlainOpen] must be the first network call in its process and the
///   first scenario on the boot. It times `PmTilesVectorTileProvider.fromSource`
///   and nothing else, and that is the number comparable with the published
///   `MAPBENCH_OPEN`.
/// - [benchOpenPhases] runs later and says so: it resolves the name, connects,
///   handshakes and issues a GET of its own before it opens anything, so the
///   open it times is warm in every way a probe can make it warm. It is there
///   for the shape of the bill, not for the headline.
Future<void> benchPlainOpen({
  required String tilesUrl,
  required void Function(String line) log,
}) async {
  final plain = Stopwatch()..start();
  try {
    final provider = await PmTilesVectorTileProvider.fromSource(tilesUrl);
    await provider.archive.close();
  } on Object catch (error) {
    log('MAPBENCH_ERROR open $error');
  }
  plain.stop();
  log('MAPBENCH_OPEN_PLAIN {"ms":${plain.elapsedMilliseconds},"first":true}');
}

/// The plain open, then the phases, in one process.
///
/// The subtraction that bounds the connection setup, `plain - warm get_ms`,
/// only means what it says when both numbers come from one process. A second
/// process starts a second client, so its first GET carries a TCP and a TLS
/// handshake of its own, and the difference would collapse to the name lookup
/// alone. Here the plain open runs first and cold, and the phases follow on a
/// connection this process has already used.
///
/// The phases' `cold` reading has a warm `dns_ms` by construction, and that is
/// expected: the open above just resolved the name. It is printed rather than
/// assumed, so a reader can see the lookup was cached.
Future<void> benchPlainOpenThenPhases({
  required String tilesUrl,
  required void Function(String line) log,
}) async {
  await benchPlainOpen(tilesUrl: tilesUrl, log: log);
  await benchOpenPhases(tilesUrl: tilesUrl, log: log);
}

/// The phases of a connection, then the open through a counting client.
///
/// Everything here is warm by construction: the phase probe resolves the name
/// and completes a handshake before the counted open runs, and the counted
/// client is reused for the first screen's tiles after it.
Future<void> benchOpenPhases({
  required String tilesUrl,
  required void Function(String line) log,
}) async {
  final uri = Uri.parse(tilesUrl);
  // One client for both probes: the second GET is the warm-connection reading.
  final client = HttpClient()..connectionTimeout = AppDuration.mapNetTimeout;
  try {
    await _probe(uri, client, 'cold', log);
    await _probe(uri, client, 'after_probe', log);

    final counting = _CountingClient(log);
    final counted = Stopwatch()..start();
    try {
      final archive = await PmTilesArchive.fromUri(uri, client: counting);
      final provider = PmTilesVectorTileProvider.fromArchive(archive);
      final tiles = Stopwatch()..start();
      // Issued together, the way the layer asks for its first screen: one
      // round trip per tile in a loop would measure the loop, not the map.
      final ids = _firstScreen(launchCity);
      final results = await Future.wait(
        ids.map((id) => provider.provide(id).then<Object?>((_) => null,
            onError: (Object error) => error)),
      );
      tiles.stop();
      final failed = results.whereType<Object>().length;
      for (final error in results.whereType<Object>()) {
        log('MAPBENCH_ERROR tile $error');
      }
      log(
        'MAPBENCH_OPEN_TILES {"ms":${tiles.elapsedMilliseconds},'
        '"tiles":${ids.length - failed},"concurrent":true}',
      );
      await archive.close();
    } on Object catch (error) {
      log('MAPBENCH_ERROR counted $error');
    }
    counted.stop();
    log('MAPBENCH_OPEN_COUNTED {"ms":${counted.elapsedMilliseconds}}');
  } finally {
    client.close(force: true);
  }
}

/// The eight z12 tiles the picker's first screen asks for at the launch city.
///
/// Taken from the committed cold-fast log, not from arithmetic: one frame asks
/// for columns 2431 to 2433 by rows 1674 to 1675, plus 2432/1673 and
/// 2432/1676. With the launch city's home tile at 2432/1674 that is two rows
/// starting at home, and one tile above and one below in the home column.
List<TileIdentity> _firstScreen(LocationFix centre) {
  final home = tileAt(centre, 12);
  final ids = <TileIdentity>[
    TileIdentity(12, home.x, home.y - 1),
    TileIdentity(12, home.x, home.y + 2),
  ];
  for (var dx = -1; dx <= 1; dx++) {
    for (var dy = 0; dy <= 1; dy++) {
      ids.add(TileIdentity(12, home.x + dx, home.y + dy));
    }
  }
  return ids;
}

/// Name lookup, TCP connect, TLS handshake and one GET, each timed on its own.
///
/// The lookup and the connect are this probe's own sockets, so they are always
/// cold for this probe. The GET goes through [client], which is shared between
/// the two probes, so the second one is the same request on a connection that
/// already exists.
///
/// The numbers are not addends. The GET's own client is used for the first time
/// in the `cold` probe, so its `get_ms` already contains a lookup, a connect
/// and a handshake: it is the whole cold connection, about four round trips,
/// and adding the three phases to it counts them twice. Read `cold` `get_ms` as
/// the connection total and `after_probe` `get_ms` as one round trip.
Future<void> _probe(
  Uri uri,
  HttpClient client,
  String phase,
  void Function(String line) log,
) async {
  final host = uri.host;
  final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
  final watch = Stopwatch()..start();
  var dns = -1;
  var tcp = -1;
  var tls = -1;
  try {
    await InternetAddress.lookup(host);
    dns = watch.elapsedMilliseconds;
    watch.reset();
    final socket = await Socket.connect(
      host,
      port,
      timeout: AppDuration.mapNetTimeout,
    );
    tcp = watch.elapsedMilliseconds;
    watch.reset();
    if (uri.scheme == 'https') {
      final secure = await SecureSocket.secure(socket, host: host);
      tls = watch.elapsedMilliseconds;
      secure.destroy();
    } else {
      socket.destroy();
    }
  } on Object catch (error) {
    log('MAPBENCH_ERROR probe $phase $error');
  }

  var getMs = -1;
  var status = 0;
  var length = -1;
  final get = Stopwatch()..start();
  try {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
    final response = await request.close();
    getMs = get.elapsedMilliseconds;
    status = response.statusCode;
    length = response.contentLength;
    await response.drain<void>();
  } on Object catch (error) {
    getMs = get.elapsedMilliseconds;
    log('MAPBENCH_ERROR get $phase $error');
  }
  // The note travels with the number, so nobody adds the phases up: on the
  // first probe the GET carries a lookup, a connect and a handshake of its own.
  final note = phase == 'cold'
      ? 'get_ms is the whole cold connection; do not add the phases to it'
      : 'get_ms is one round trip on the connection the first probe left open';
  log(
    'MAPBENCH_NET {"phase":"$phase","dns_ms":$dns,"tcp_ms":$tcp,'
    '"tls_ms":$tls,"get_ms":$getMs,"status":$status,'
    '"content_length":$length,"note":"$note"}',
  );
}

/// An `http.Client` that logs every request it sends, and when its bytes
/// arrived, so a total can be read as the requests it is made of.
class _CountingClient extends http.BaseClient {
  _CountingClient(this._log);

  final void Function(String line) _log;
  final http.Client _inner = http.Client();
  int _sent = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final n = ++_sent;
    final range = request.headers[HttpHeaders.rangeHeader] ?? '';
    final watch = Stopwatch()..start();
    final response = await _inner.send(request);
    final headersMs = watch.elapsedMilliseconds;
    var bytes = 0;
    var bodyMs = -1;

    void report() {
      _log(
        'MAPBENCH_HTTP {"n":$n,"range":"$range","status":${response.statusCode},'
        '"headers_ms":$headersMs,"body_ms":$bodyMs,"bytes":$bytes}',
      );
    }

    final stream = response.stream.transform(
      StreamTransformer<List<int>, List<int>>.fromHandlers(
        handleData: (chunk, sink) {
          bytes += chunk.length;
          sink.add(chunk);
        },
        handleDone: (sink) {
          bodyMs = watch.elapsedMilliseconds;
          report();
          sink.close();
        },
        handleError: (error, stack, sink) {
          bodyMs = watch.elapsedMilliseconds;
          report();
          sink.addError(error, stack);
        },
      ),
    );
    return http.StreamedResponse(
      stream,
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
