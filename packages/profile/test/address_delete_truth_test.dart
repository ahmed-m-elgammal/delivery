import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:profile/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The case Ali is in: the delete lands, and the step that picks a new default
/// dies on the broken row behind it.
///
/// `delete` used to call the unguarded writer, so the inner catch never fired:
/// the raw PostgrestException escaped to the outer guard, became `blocked`, the
/// list was never reloaded, and the customer read "one of your saved addresses
/// can't be changed" over a list that still held the address they had deleted.
class _Scripted extends http.BaseClient {
  _Scripted(this.answers);

  final List<({int status, String body})> answers;
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final answer = answers[calls < answers.length ? calls : answers.length - 1];
    calls++;
    return http.StreamedResponse(
      Stream.value(utf8.encode(answer.body)),
      answer.status,
      request: request,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

const _session =
    '{"access_token":"token","token_type":"bearer","expires_in":3600,'
    '"expires_at":4102444800,"refresh_token":"refresh","user":'
    '{"id":"11111111-1111-4111-8111-111111111111","aud":"authenticated",'
    '"role":"authenticated","email":"a@b.co","created_at":"2026-01-01T00:00:00Z"}}';

SupabaseAddressRepository _repository(_Scripted client) {
  final supabase = SupabaseClient(
    'https://recorded.supabase.co',
    'anon-key',
    httpClient: client,
  );
  addTearDown(supabase.dispose);
  supabase.auth.recoverSession(_session);
  return SupabaseAddressRepository(supabase);
}

void main() {
  test('a delete that landed, whose new default did not, says which half', () async {
    // delete (204), read what is left (one row, not default), clear the old
    // default (204), set the new one (refused by the row rule)
    final client = _Scripted([
      (status: 204, body: ''),
      (
        status: 200,
        body: '[{"id":"a2","label":"Work","line":"4 Port Said St","phone":'
            '"01000000002","is_default":false,"lat":null,"lon":null}]',
      ),
      (status: 204, body: ''),
      (
        status: 400,
        body: '{"message":"new row for relation \\"addresses\\" violates check '
            'constraint \\"addresses_line_is_an_address\\"","code":"23514"}',
      ),
    ]);

    await expectLater(
      _repository(client).delete('a1'),
      throwsA(
        isA<AddressWriteFailure>().having(
          (failure) => failure.code,
          'code',
          AddressWriteFailure.defaultAfterDelete,
        ),
      ),
    );
  });

  test('a session that ended at the default step says to sign in', () async {
    // the delete landed, then the session ended: telling the customer to choose
    // a new default is advice they cannot follow until they sign in
    final client = _Scripted([
      (status: 204, body: ''),
      (
        status: 200,
        body: '[{"id":"a2","label":"Work","line":"4 Port Said St","phone":'
            '"01000000002","is_default":false,"lat":null,"lon":null}]',
      ),
      (
        status: 401,
        body: '{"message":"JWT expired","code":"PGRST301"}',
      ),
    ]);

    await expectLater(
      _repository(client).delete('a1'),
      throwsA(
        isA<AddressWriteFailure>().having(
          (failure) => failure.code,
          'code',
          AddressWriteFailure.deleteSignedOut,
        ),
      ),
    );
  });

  test('a delete the row rule refuses is blocked, not a half delete', () async {
    final client = _Scripted([
      (
        status: 400,
        body: '{"message":"new row for relation \\"addresses\\" violates check '
            'constraint \\"addresses_line_is_an_address\\"","code":"23514"}',
      ),
    ]);

    await expectLater(
      _repository(client).delete('a1'),
      throwsA(
        isA<AddressWriteFailure>().having(
          (failure) => failure.code,
          'code',
          AddressWriteFailure.blocked,
        ),
      ),
    );
  });
}
