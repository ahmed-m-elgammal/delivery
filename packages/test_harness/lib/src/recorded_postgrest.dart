import 'dart:convert';

import 'package:http/http.dart' as http;

/// A Supabase project that answers from recorded bodies.
///
/// The contract tests pin what the server sends: a function's answer recorded
/// from a real database. Handing those bytes back through the real client
/// stack means the parse under test is the app's own, and [requests] proves
/// which function the app called with which arguments, so a renamed RPC or a
/// renamed parameter fails here instead of on a rider's phone.
///
/// Keys are the path after the project URL, e.g. `/rest/v1/rpc/rider_orders`.
/// A path with no recorded body answers 404, the way an unknown function does.
class RecordedPostgrest extends http.BaseClient {
  RecordedPostgrest(this.bodies, {this.status = 200});

  /// Recorded response bodies, by request path.
  final Map<String, String> bodies;

  /// The status every answer carries; PostgREST sends 400 for a raised code.
  final int status;

  final List<http.Request> requests = [];

  /// Every path the client asked for, in order.
  List<String> get paths => [for (final r in requests) r.url.path];

  /// The one request to [path], so a test can read its JSON body.
  http.Request requestTo(String path) => requests.firstWhere(
    (r) => r.url.path == path,
    orElse: () => throw StateError('no request to $path; sent $paths'),
  );

  /// The JSON body of the request to [path].
  Map<String, dynamic> paramsTo(String path) =>
      (jsonDecode(requestTo(path).body) as Map).cast<String, dynamic>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final req = request as http.Request;
    requests.add(req);
    final body = bodies[req.url.path];
    if (body == null) {
      return http.StreamedResponse(
        Stream.value(
          utf8.encode('{"message":"no recorded body for ${req.url.path}"}'),
        ),
        404,
        request: req,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    }
    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      status,
      request: req,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

/// The error body PostgREST sends for a raised `P0001`, carrying the code the
/// server raised in `message` - what every client here matches on.
String raisedBody(String message) => jsonEncode({
  'code': 'P0001',
  'message': message,
  'details': null,
  'hint': null,
});
