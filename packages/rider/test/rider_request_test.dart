import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The driver-mode request as a script: [state] is the row the account holds,
/// [phone] the number Ali would ring, [error] what the next write does (null
/// accepts), and the counters say how many writes reached the server.
class _Requests implements RiderRequestRepository {
  _Requests({this.state = RiderRequestState.none, this.phone = '01000000001'});

  RiderRequestState state;
  String? phone;
  DateTime? requestedAt;
  DateTime? decidedAt;
  String? generation = 'gen-0001';
  Object? error;
  Object? readError;
  int asks = 0;
  int cancels = 0;
  int reads = 0;
  int roleReads = 0;
  String? cancelledGeneration;

  @override
  Future<RiderRequestSnapshot> read() async {
    reads++;
    final fail = readError;
    if (fail != null) throw fail;
    return RiderRequestSnapshot(
      state: state,
      phone: phone,
      requestedAt: requestedAt,
      decidedAt: decidedAt,
      generation: generation,
    );
  }

  @override
  Future<RiderRequestState> readRole() async {
    roleReads++;
    final fail = readError;
    if (fail != null) throw fail;
    return state;
  }

  @override
  Future<RiderRequestState> request() async {
    asks++;
    final fail = error;
    if (fail != null) throw fail;
    requestedAt = DateTime(2026, 12, 15);
    decidedAt = null;
    return state = RiderRequestState.requested;
  }

  @override
  Future<void> cancel({required String generation}) async {
    cancels++;
    cancelledGeneration = generation;
    final fail = error;
    if (fail != null) throw fail;
    state = RiderRequestState.none;
    requestedAt = null;
  }
}

void main() {
  test('the screen reads the row and the phone Ali would ring', () async {
    final requests = _Requests();
    final vm = RiderRequestViewModel(repository: requests);
    expect(vm.snapshot, isNull);
    await vm.load();
    expect(vm.state, RiderRequestState.none);
    expect(vm.snapshot!.phone, '01000000001');
    expect(vm.snapshot!.canSend, isTrue);
    expect(vm.failed, isFalse);
  });

  test('a request writes the row and the screen shows it waiting', () async {
    final requests = _Requests();
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    await vm.send();
    expect(requests.asks, 1);
    expect(vm.state, RiderRequestState.requested);
    expect(vm.hasFailure, isFalse);
    expect(vm.sending, isFalse);
  });

  test('a request without a phone is not sent at all', () async {
    final requests = _Requests(phone: null);
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    expect(vm.snapshot!.canSend, isFalse);
    await vm.send();
    expect(requests.asks, 0);
    expect(vm.state, RiderRequestState.none);
  });

  test('two taps send one request', () async {
    final requests = _Requests();
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    await Future.wait([vm.send(), vm.send()]);
    expect(requests.asks, 1);
    expect(vm.state, RiderRequestState.requested);
  });

  test('an approved rider cannot ask, so cannot drop their own role', () async {
    final requests = _Requests(state: RiderRequestState.approved);
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    await vm.send();
    expect(requests.asks, 0);
    expect(vm.state, RiderRequestState.approved);
  });

  test('a refused account may ask again', () async {
    final requests = _Requests(state: RiderRequestState.rejected);
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    expect(vm.state!.canAsk, isTrue);
    await vm.send();
    expect(requests.asks, 1);
    expect(vm.state, RiderRequestState.requested);
  });

  test('a stopped rider cannot ask on their own', () async {
    final requests = _Requests(state: RiderRequestState.revoked);
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    expect(vm.state!.canAsk, isFalse);
    await vm.send();
    expect(requests.asks, 0);
    expect(vm.state, RiderRequestState.revoked);
  });

  test('a fresh refusal waits out the cooldown before it may ask again', () {
    final now = DateTime(2026, 12, 15, 12);
    final fresh = RiderRequestSnapshot(
      state: RiderRequestState.rejected,
      phone: '01000000001',
      decidedAt: now.subtract(const Duration(hours: 2)),
    );
    expect(fresh.coolingDown(now), isTrue);
    expect(fresh.askAgainAt, now.subtract(const Duration(hours: 2)).add(const Duration(hours: 24)));
    final past = RiderRequestSnapshot(
      state: RiderRequestState.rejected,
      phone: '01000000001',
      decidedAt: now.subtract(const Duration(hours: 25)),
    );
    expect(past.coolingDown(now), isFalse);
    // nothing to count from, and a stopped rider never asks at all
    expect(
      const RiderRequestSnapshot(state: RiderRequestState.rejected).coolingDown(now),
      isFalse,
    );
    expect(
      RiderRequestSnapshot(
        state: RiderRequestState.revoked,
        decidedAt: now.subtract(const Duration(hours: 2)),
      ).coolingDown(now),
      isFalse,
    );
  });

  test('cancelling takes a pending request back and reads the row again', () async {
    final requests = _Requests(state: RiderRequestState.requested);
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    await vm.cancel();
    expect(requests.cancels, 1);
    expect(requests.cancelledGeneration, 'gen-0001',
        reason: 'the cancel names the application the screen showed');
    expect(vm.state, RiderRequestState.none);
    expect(requests.reads, 2);
  });

  test('the server saying already a rider turns the screen into approved', () async {
    final requests = _Requests()
      ..error = const RiderRequestRefusal(RiderRequestRefusalCode.alreadyARider);
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    await vm.send();
    expect(vm.state, RiderRequestState.approved);
    expect(vm.refusal, RiderRequestRefusalCode.alreadyARider);
    expect(vm.hasFailure, isTrue);
    vm.clearFailure();
    expect(vm.hasFailure, isFalse);
  });

  test('a refused cancel leaves the row as the server has it', () async {
    final requests = _Requests(state: RiderRequestState.approved)
      ..error = const RiderRequestRefusal(RiderRequestRefusalCode.noRequest);
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    await vm.cancel();
    expect(vm.refusal, RiderRequestRefusalCode.noRequest);
    expect(vm.state, RiderRequestState.approved);
    expect(requests.reads, 2);
  });

  test('a write that never reached the server is flagged once', () async {
    final requests = _Requests()..error = Exception('offline');
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    await vm.send();
    expect(vm.hasFailure, isTrue);
    expect(vm.refusal, isNull);
    expect(vm.state, RiderRequestState.none);
    vm.clearFailure();
    expect(vm.hasFailure, isFalse);
  });

  test('a failed read shows the error state, and a retry reads again', () async {
    final requests = _Requests()..readError = Exception('offline');
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    expect(vm.failed, isTrue);
    requests.readError = null;
    await vm.load();
    expect(vm.failed, isFalse);
    expect(vm.state, RiderRequestState.none);
    expect(requests.reads, 2);
  });

  test('the Account row says where the request stands', () async {
    final requests = _Requests(state: RiderRequestState.rejected);
    final row = RiderRequestRowViewModel(requests: requests);
    expect(row.state, isNull);
    await row.load();
    expect(row.state, RiderRequestState.rejected);
    requests.state = RiderRequestState.requested;
    await row.load();
    expect(row.state, RiderRequestState.requested);
  });

  test('the Account row reads the status alone, never the phone', () async {
    final requests = _Requests(state: RiderRequestState.requested);
    final row = RiderRequestRowViewModel(requests: requests);
    await row.load();
    expect(row.state, RiderRequestState.requested);
    expect(requests.roleReads, 1);
    expect(requests.reads, 0, reason: 'one column, not the whole snapshot');
  });

  test('a cancel with no application named changes nothing', () async {
    final requests = _Requests(state: RiderRequestState.requested)
      ..generation = null;
    final vm = RiderRequestViewModel(repository: requests);
    await vm.load();
    await vm.cancel();
    expect(requests.cancels, 0, reason: 'nothing to name, so nothing is sent');
    expect(vm.refusal, RiderRequestRefusalCode.requestChanged);
  });

  test('a phone is only a phone when the server would accept it', () {
    RiderRequestSnapshot withPhone(String? phone) =>
        RiderRequestSnapshot(state: RiderRequestState.none, phone: phone);
    expect(withPhone('01000000001').hasPhone, isTrue);
    expect(withPhone('+20 100 000 0001').hasPhone, isTrue);
    expect(withPhone('(010) 0000-0001').hasPhone, isTrue);
    expect(withPhone('12345').hasPhone, isFalse, reason: 'too few digits');
    expect(withPhone('').hasPhone, isFalse);
    expect(withPhone(null).hasPhone, isFalse);
    expect(withPhone('0100abc0001').hasPhone, isFalse, reason: 'not a number');
    expect(
      withPhone('0100000000000000000000000001').hasPhone,
      isFalse,
      reason: 'longer than the server stores',
    );
    expect(withPhone('01000000000000001').hasPhone, isFalse, reason: 'too many digits');
  });

  test('a failed read leaves the row saying what it said', () async {
    final requests = _Requests(state: RiderRequestState.revoked);
    final row = RiderRequestRowViewModel(requests: requests);
    await row.load();
    requests.readError = Exception('offline');
    await row.load();
    expect(row.state, RiderRequestState.revoked);
  });

  test('every status the server holds maps to one state', () {
    expect(riderRequestStateOf(null), RiderRequestState.none);
    expect(riderRequestStateOf('requested'), RiderRequestState.requested);
    expect(riderRequestStateOf('rejected'), RiderRequestState.rejected);
    expect(riderRequestStateOf('revoked'), RiderRequestState.revoked);
    expect(riderRequestStateOf('approved'), RiderRequestState.approved);
    expect(riderRequestStateOf('something new'), RiderRequestState.none);
    expect(RiderRequestState.none.canAsk, isTrue);
    expect(RiderRequestState.rejected.canAsk, isTrue);
    expect(RiderRequestState.revoked.canAsk, isFalse);
    expect(RiderRequestState.requested.canAsk, isFalse);
    expect(RiderRequestState.approved.canAsk, isFalse);
    expect(RiderRequestState.approved.isRider, isTrue);
  });

  test('a row time is read as a local moment, and junk as none', () {
    final at = riderRequestTimeOf('2026-12-15T09:00:00+00:00');
    expect(at, isNotNull);
    expect(at!.isUtc, isFalse);
    expect(at.toUtc(), DateTime.utc(2026, 12, 15, 9));
    expect(riderRequestTimeOf(null), isNull);
    expect(riderRequestTimeOf(''), isNull);
    expect(riderRequestTimeOf('yesterday'), isNull);
    expect(riderRequestTimeOf(12), isNull);
  });

  test('every refusal is read from the server codes', () {
    for (final (text, code) in [
      ('rider:not_signed_in', RiderRequestRefusalCode.notSignedIn),
      ('rider:no_phone', RiderRequestRefusalCode.noPhone),
      ('rider:already_a_rider', RiderRequestRefusalCode.alreadyARider),
      ('rider:no_request', RiderRequestRefusalCode.noRequest),
      ('rider:not_eligible', RiderRequestRefusalCode.notEligible),
      ('rider:request_cooldown', RiderRequestRefusalCode.requestCooldown),
    ]) {
      final refusal = riderRequestRefusalFromError(PostgrestException(message: text));
      expect(refusal?.code, code, reason: text);
    }
    expect(
      riderRequestRefusalFromError(
        PostgrestException(message: 'permission denied'),
      ),
      isNull,
    );
  });
}
