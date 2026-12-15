import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_presence_view_model.dart';

import 'support/fake_account.dart';
import 'support/fake_shift.dart';

/// The ordering of the pill's write: the state must not move until the server
/// has answered. Every test holds the write open with a Completer, because
/// without one an optimistic flip and an accepted write look the same.
void main() {
  RiderPresenceViewModel vm(
    FakeAccount a, {
    bool? unfinished = false,
    FakeShifts? shifts,
  }) => RiderPresenceViewModel(
    shifts: shifts ?? FakeShifts(shift: FakeShifts.open(online: a.online)),
    account: a,
    hasUnfinished: () => unfinished,
  );

  test(
    'going offline: the pill stays online while the write is open',
    () async {
      final a = FakeAccount(online: true)..gate = Completer<void>();
      final v = vm(a);
      await v.load();
      final write = v.goOffline();
      await Future<void>.delayed(Duration.zero);
      expect(a.onlineWrites, [false], reason: 'the RPC was called');
      expect(v.online, isTrue, reason: 'nothing accepted yet, so no flip');
      expect(v.busy, isTrue);
      a.gate!.complete();
      await write;
      expect(v.online, isFalse, reason: 'flips only once the server accepted');
      expect(v.busy, isFalse);
    },
  );

  test('going online: same ordering, no early flip', () async {
    final a = FakeAccount()..gate = Completer<void>();
    final v = vm(a);
    await v.load();
    final write = v.goOnline();
    await Future<void>.delayed(Duration.zero);
    expect(v.online, isFalse);
    a.gate!.complete();
    await write;
    expect(v.online, isTrue);
  });

  test(
    'a refusal that arrives late never shows the new state, even briefly',
    () async {
      final a = FakeAccount(online: true)
        ..gate = Completer<void>()
        ..nextWrite = const RiderRefusal(RiderRefusalCode.activePart);
      final v = vm(a, unfinished: null);
      final seen = <bool?>[];
      await v.load();
      v.addListener(() => seen.add(v.online));
      final write = v.goOffline();
      await Future<void>.delayed(Duration.zero);
      a.gate!.complete();
      await write;
      expect(seen, isNotEmpty);
      expect(
        seen.every((s) => s == true),
        isTrue,
        reason: 'every notification showed the server state, online',
      );
      expect(v.refusal, RiderRefusalCode.activePart);
    },
  );

  test(
    'a failed write then a good one: the notice clears and state follows',
    () async {
      final a = FakeAccount(online: true)..nextWrite = Exception('offline');
      final v = vm(a);
      await v.load();
      await v.goOffline();
      expect(v.writeFailed, isTrue);
      a.nextWrite = null;
      await v.goOffline();
      expect(v.writeFailed, isFalse);
      expect(v.refusal, isNull);
      expect(v.online, isFalse);
    },
  );

  test(
    'an error the client has no code for is "didn\'t change", not a refusal',
    () async {
      // the Supabase layer rethrows anything it cannot map; the pill must show
      // the retry line and keep the state, never a blank or a raw error
      final a = FakeAccount(online: true)
        ..nextWrite = StateError('rider:something_new');
      final v = vm(a);
      await v.load();
      await v.goOffline();
      expect(v.online, isTrue);
      expect(v.writeFailed, isTrue);
      expect(v.refusal, isNull);
    },
  );

  test(
    'three states: on shift online, on shift offline, and no riders row',
    () async {
      final on = vm(FakeAccount(online: true));
      await on.load();
      expect((on.online, on.noRiderRow), (true, false));
      final off = vm(FakeAccount());
      await off.load();
      expect((off.online, off.noRiderRow), (false, false));
      // a riders row the server does not have is not a state he can be in: the
      // payload says so and the bar says so, instead of offering a start
      final none = vm(
        FakeAccount(),
        shifts: FakeShifts(
          shift: FakeShifts.open(hasRiderRow: false, online: false),
        ),
      );
      await none.load();
      expect((none.online, none.noRiderRow), (false, true));
    },
  );

  test('a row that appears later clears the no-row state', () async {
    final shifts = FakeShifts(
      shift: FakeShifts.open(hasRiderRow: false, online: false),
    );
    final v = vm(FakeAccount(), shifts: shifts);
    await v.load();
    expect(v.noRiderRow, isTrue);
    shifts.shift = FakeShifts.open();
    await v.load();
    expect((v.online, v.noRiderRow), (true, false));
  });

  test(
    'a load that fails is an explicit unknown state, never guessed',
    () async {
      final v = vm(FakeAccount(), shifts: _FailingShifts());
      expect(
        v.loadFailed,
        isFalse,
      ); // before the first read: nothing to say yet
      await v.load();
      expect(v.online, isNull);
      expect(v.noRiderRow, isFalse);
      expect(v.loadFailed, isTrue);
    },
  );

  test('a retry after a failed load clears the unknown state', () async {
    final shifts = _FlakyShifts();
    final v = vm(FakeAccount(), shifts: shifts);
    await v.load();
    expect(v.loadFailed, isTrue);
    shifts.failing = false;
    await v.load();
    expect((v.online, v.loadFailed), (true, false));
  });

  test('a failed re-read keeps the state already known', () async {
    final shifts = _FlakyShifts()..failing = false;
    final v = vm(FakeAccount(), shifts: shifts);
    await v.load();
    shifts.failing = true;
    await v.load();
    expect((v.online, v.loadFailed), (true, false));
  });

  test(
    'refusalIsHidden only when the server refused AND the list is empty',
    () async {
      for (final (hidden, code, expected) in [
        (true, RiderRefusalCode.activePart, true),
        (false, RiderRefusalCode.activePart, false),
        (true, RiderRefusalCode.noRiderRow, false),
      ]) {
        final a = FakeAccount(online: true)..nextWrite = RiderRefusal(code);
        final v = RiderPresenceViewModel(
          shifts: FakeShifts(shift: FakeShifts.open(online: a.online)),
          account: a,
          hasUnfinished: () => null,
          isHidden: () => hidden,
        );
        await v.load();
        await v.goOffline();
        expect(v.refusalIsHidden, expected, reason: '$hidden $code');
      }
    },
  );
}

class _FailingShifts extends FakeShifts {
  @override
  Future<RiderShift> load() async => throw Exception('offline');
}

class _FlakyShifts extends FakeShifts {
  bool failing = true;

  @override
  Future<RiderShift> load() async {
    if (failing) throw Exception('offline');
    return shift;
  }
}
