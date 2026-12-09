import 'dart:async';
import 'dart:io';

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
/// and the request are each a round trip. This probe separates them, and it
/// measures the same three things twice so the second reading says what a warm
/// connection is worth:
///
/// - [phase]: name lookup, TCP connect, TLS handshake, and a real GET through a
///   client that is kept across both probes, so the second GET reuses the
///   connection the first one left open. Its `get_ms` is then one round trip
///   rather than four.
/// - the plain open: `PmTilesVectorTileProvider.fromSource`, which is the call
///   the picker makes, timed with nothing around it.
/// - the counted open: the same archive built on a client that logs every
///   request it sends, so the open's request count and its time to first byte
///   are read from the requests themselves rather than inferred from a total.
///
/// Order matters and is fixed: phase probe, plain open, phase probe again,
/// counted open. The first probe pays the name lookup a previous request can
/// warm, so it runs before anything else in the run.
Future<void> benchOpen({
  required String tilesUrl,
  required void Function(String line) log,
}) async {
  final uri = Uri.parse(tilesUrl);
  // One client for both probes: the second GET is the warm-connection reading.
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    await _probe(uri, client, 'cold', log);

    final plain = Stopwatch()..start();
    try {
      final provider = await PmTilesVectorTileProvider.fromSource(tilesUrl);
      await provider.archive.close();
    } on Object catch (error) {
      log('MAPBENCH_ERROR open $error');
    }
    plain.stop();
    log('MAPBENCH_OPEN_PLAIN {"ms":${plain.elapsedMilliseconds}}');

    await _probe(uri, client, 'after_open', log);

    final counting = _CountingClient(log);
    final counted = Stopwatch()..start();
    try {
      final archive = await PmTilesArchive.fromUri(uri, client: counting);
      final provider = PmTilesVectorTileProvider.fromArchive(archive);
      final tiles = Stopwatch()..start();
      var fetched = 0;
      for (final id in _firstScreen(launchCity)) {
        try {
          await provider.provide(id);
          fetched++;
        } on Object catch (error) {
          log('MAPBENCH_ERROR tile $error');
        }
      }
      tiles.stop();
      log(
        'MAPBENCH_OPEN_TILES {"ms":${tiles.elapsedMilliseconds},'
        '"tiles":$fetched}',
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

/// The eight z12 tiles the first screen asks for at the picker's opening
/// viewport: three columns by two rows, plus the two partial columns the
/// viewport clips. The same rect the arrival section of the page reads.
List<TileIdentity> _firstScreen(LocationFix centre) {
  final home = tileAt(centre, 12);
  final ids = <TileIdentity>[];
  for (var dx = -1; dx <= 1; dx++) {
    for (var dy = -1; dy <= 0; dy++) {
      ids.add(TileIdentity(12, home.x + dx, home.y + dy));
    }
  }
  return ids;
}

/// Name lookup, TCP connect, TLS handshake and one GET, each timed on its own.
///
/// The lookup and the connect are this probe's own sockets, so they are always
/// cold: the point is what each phase costs, not what a warm one saves. The GET
/// goes through [client], which is shared between the two probes, so the second
/// one is the same request on a connection that already exists.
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
      timeout: const Duration(seconds: 20),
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
  log(
    'MAPBENCH_NET {"phase":"$phase","dns_ms":$dns,"tcp_ms":$tcp,'
    '"tls_ms":$tls,"get_ms":$getMs,"status":$status,'
    '"content_length":$length}',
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
