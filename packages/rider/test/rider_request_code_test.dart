import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The account's row as a script, plus the code redemption beside it: [code]
/// answers what a redemption does, and the counters say how many writes reached
/// the server.
class _Requests implements RiderRequestRepository, RiderCodeRedeemer {
  _Requests({
    this.state = RiderRequestState.none,
    this.phone = '01000000001',
    this.codeState = RiderRequestState.approved,
  });

  RiderRequestState state;
  String? phone;
  RiderRequestState codeState;
  Object? codeError;
  int asks = 0;
  int cancels = 0;
  int reads = 0;
  int redemptions = 0;
  String? redeemedCode;

  @override
  Future<RiderRequestSnapshot> read() async {
    reads++;
    return RiderRequestSnapshot(state: state, phone: phone);
  }

  @override
  Future<RiderRequestState> readRole() async => state;

  @override
  Future<RiderRequestState> request() async {
    asks++;
    return state = RiderRequestState.requested;
  }

  @override
  Future<void> cancel({required String generation}) async {
    cancels++;
  }

  @override
  Future<RiderRequestState> redeem(String code) async {
    redemptions++;
    redeemedCode = code;
    final fail = codeError;
    if (fail != null) throw fail;
    return state = codeState;
  }
}

/// A build that can ask but cannot redeem: the screen draws no code field.
class _AskOnly implements RiderRequestRepository {
  @override
  Future<RiderRequestSnapshot> read() async =>
      const RiderRequestSnapshot(state: RiderRequestState.none);

  @override
  Future<RiderRequestState> readRole() async => RiderRequestState.none;

  @override
  Future<RiderRequestState> request() async => RiderRequestState.requested;

  @override
  Future<void> cancel({required String generation}) async {}
}

void main() {
  group('the code field', () {
    test('is off until something is typed, and off on a build with no redeemer', () async {
      final withCode = RiderRequestViewModel(
        repository: _Requests(),
        codes: _Requests(),
      );
      await withCode.load();
      expect(withCode.canRedeem, isFalse, reason: 'nothing typed yet');

      withCode.setCode('   ');
      expect(withCode.canRedeem, isFalse, reason: 'spaces are not a code');

      withCode.setCode('ABCD2345JK');
      expect(withCode.canRedeem, isTrue);

      final noCode = RiderRequestViewModel(repository: _AskOnly());
      await noCode.load();
      noCode.setCode('ABCD2345JK');
      expect(noCode.canRedeem, isFalse,
          reason: 'a build with no backend draws no field and sends nothing');
    });

    test('an accepted code approves the account and empties the field', () async {
      final requests = _Requests();
      final model = RiderRequestViewModel(repository: requests, codes: requests);
      await model.load();
      model.setCode(' ABCD-2345-JK ');
      await model.redeem();

      expect(requests.redeemedCode, 'ABCD-2345-JK',
          reason: 'the server normalises it, so the client sends what was typed');
      expect(model.state, RiderRequestState.approved);
      expect(model.code, isEmpty);
      expect(model.refusal, isNull);
    });

    test('an unusable code leaves the row where it was and says so once', () async {
      final requests = _Requests()
        ..codeError = const RiderRequestRefusal(RiderRequestRefusalCode.codeUnusable);
      final model = RiderRequestViewModel(repository: requests, codes: requests);
      await model.load();
      model.setCode('ZZZZZZZZZZ');
      await model.redeem();

      expect(model.state, RiderRequestState.none, reason: 'nothing was granted');
      expect(model.refusal, RiderRequestRefusalCode.codeUnusable);
      expect(model.code, 'ZZZZZZZZZZ', reason: 'the code stays for the person to fix');

      model.setCode('ZZZZZZZZZ2');
      expect(model.refusal, isNull, reason: 'typing clears the line about the last try');
    });

    test('an account that is already a rider is shown as one, not as a failure',
        () async {
      final requests = _Requests()
        ..codeError =
            const RiderRequestRefusal(RiderRequestRefusalCode.alreadyARider);
      final model = RiderRequestViewModel(repository: requests, codes: requests);
      await model.load();
      model.setCode('ABCD2345JK');
      await model.redeem();

      expect(model.state, RiderRequestState.approved);
    });

    test('a second tap while one redemption is in flight does nothing', () async {
      final requests = _Requests();
      final model = RiderRequestViewModel(repository: requests, codes: requests);
      await model.load();
      model.setCode('ABCD2345JK');
      final first = model.redeem();
      final second = model.redeem();
      await Future.wait([first, second]);

      expect(requests.redemptions, 1);
    });
  });

  group('the server answer', () {
    PostgrestException failure(String message) => PostgrestException(message: message);

    test('maps the code refusals and leaves anything else alone', () {
      expect(
        riderRequestRefusalFromError(failure('role:code_unusable'))?.code,
        RiderRequestRefusalCode.codeUnusable,
      );
      expect(
        riderRequestRefusalFromError(failure('role:already_a_rider'))?.code,
        RiderRequestRefusalCode.alreadyARider,
      );
      expect(
        riderRequestRefusalFromError(failure('role:not_signed_in'))?.code,
        RiderRequestRefusalCode.notSignedIn,
      );
      expect(
        riderRequestRefusalFromError(failure('role:not_eligible'))?.code,
        RiderRequestRefusalCode.notEligible,
        reason: 'driver mode taken away is not handed back by a code',
      );
      expect(
        riderRequestRefusalFromError(failure('role:request_rejected'))?.code,
        RiderRequestRefusalCode.requestRejected,
        reason: 'a refusal stands, and the person is pointed at asking again or the team',
      );
      expect(
        riderRequestRefusalFromError(failure('role:code_generation_failed')),
        isNull,
        reason: 'an admin-side refusal is not something the screen words',
      );
      expect(riderRequestRefusalFromError(failure('boom')), isNull);
    });
  });
}
