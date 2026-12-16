import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:pmtiles/pmtiles.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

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
  await _plainOpen(tilesUrl: tilesUrl, log: log, first: true);
  // The same call again in the same process, and the difference between the two
  // is what being first cost. Without it "first":true is a claim nothing in the
  // log can check: a second open that costs the same says the first one was not
  // cold, whatever the label says.
  await _plainOpen(tilesUrl: tilesUrl, log: log, first: false);
}

Future<void> _plainOpen({
  required String tilesUrl,
  required void Function(String line) log,
  required bool first,
}) async {
  final plain = Stopwatch()..start();
  try {
    final provider = await PmTilesVectorTileProvider.fromSource(tilesUrl);
    await provider.archive.close();
  } on Object catch (error) {
    log('MAPBENCH_ERROR open $error');
  }
  plain.stop();
  log('MAPBENCH_OPEN_PLAIN {"ms":${plain.elapsedMilliseconds},"first":$first}');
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
  required LocationFix centre,
  required void Function(String line) log,
}) async {
  await benchPlainOpen(tilesUrl: tilesUrl, log: log);
  await benchOpenPhases(tilesUrl: tilesUrl, centre: centre, log: log);
}

/// The phases of a connection, then the open through a counting client.
///
/// Everything here is warm by construction: the phase probe resolves the name
/// and completes a handshake before the counted open runs, and the counted
/// client is reused for the first screen's tiles after it.
Future<void> benchOpenPhases({
  required String tilesUrl,
  required LocationFix centre,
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
    PmTilesArchive? opened;
    try {
      opened = await PmTilesArchive.fromUri(uri, client: counting);
    } on Object catch (error) {
      log('MAPBENCH_ERROR counted $error');
    }
    counted.stop();
    // The open alone, and it used to be the open and the first screen: the
    // stopwatch ran until the eight tiles had arrived, so a 2.6 s open was
    // reported as 5.6 s. The tiles are timed on their own, below.
    log('MAPBENCH_OPEN_COUNTED {"ms":${counted.elapsedMilliseconds}}');
    final archive = opened;
    if (archive == null) return;
    try {
      final provider = PmTilesVectorTileProvider.fromArchive(archive);
      final tiles = Stopwatch()..start();
      // Issued together, the way the layer asks for its first screen: one
      // round trip per tile in a loop would measure the loop, not the map.
      final ids = _firstScreen(centre);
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
    } on Object catch (error) {
      log('MAPBENCH_ERROR tiles $error');
    }
    await archive.close();
  } finally {
    client.close(force: true);
  }
}

/// The eight z12 tiles the picker's first screen asks for at [centre].
///
/// Taken from the committed cold-fast log, not from arithmetic: one frame asks
/// for columns 2431 to 2433 by rows 1674 to 1675, plus 2432/1673 and
/// 2432/1676. With the home tile at 2432/1674 that is two rows starting at
/// home, and one tile above and one below in the home column.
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

/// An `http.Client` that logs every request it sends, when its bytes arrived,
/// and whether it opened a socket of its own.
///
/// The last part is the question the first screen leaves open: the archive's
/// leaf read reused the connection the open had left, and the seven data reads
/// that followed each opened their own. `dart:io` does not expose a socket's
/// local port, so the fact is taken from `connectionFactory`, which runs only
/// when the client needs a new connection: a request that saw the factory fire
/// opened one, and a request that did not reused the connection before it.
/// That is the same fact as the socket count, and it needs no new instrument
/// inside the app.
class _CountingClient extends http.BaseClient {
  _CountingClient(this._log) {
    final client = HttpClient()..connectionTimeout = AppDuration.mapNetTimeout;
    client.connectionFactory =
        (Uri uri, String? proxyHost, int? proxyPort) async {
      final task = await Socket.startConnect(
        proxyHost ?? uri.host,
        proxyPort ?? (uri.scheme == 'https' ? 443 : 80),
      );
      task.socket.then((socket) {
        _opened++;
        // nothing else listens to the socket, and a close must not surface as
        // an unhandled error
        socket.done.then((_) {}, onError: (Object _) {}).ignore();
      }, onError: (Object _) {});
      return task;
    };
    _inner = IOClient(client);
  }

  final void Function(String line) _log;
  late final http.Client _inner;
  int _sent = 0;
  int _opened = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final n = ++_sent;
    final range = request.headers[HttpHeaders.rangeHeader] ?? '';
    final socketsBefore = _opened;
    final watch = Stopwatch()..start();
    final response = await _inner.send(request);
    final headersMs = watch.elapsedMilliseconds;
    final opened = _opened - socketsBefore;
    var bytes = 0;
    var bodyMs = -1;

    void report() {
      _log(
        'MAPBENCH_HTTP {"n":$n,"range":"$range","status":${response.statusCode},'
        '"headers_ms":$headersMs,"body_ms":$bodyMs,"bytes":$bytes,'
        '"connection":"${response.headers['connection'] ?? ''}",'
        '"new_sockets":$opened,"sockets":$_opened}',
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
