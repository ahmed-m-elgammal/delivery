import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';
import 'package:rider/src/presentation/rider_done_view_model.dart';

import 'support/account_harness.dart';
import 'support/fake_statement.dart';

/// The gate for the Done tab. Three kinds of check the builder's tests do not
/// carry: a paging race against a server model, the paid-in-full moment read as
/// a story, and mutation controls (each states a wrong screen and expects the
/// right assertion NOT to hold, so the assertion is shown able to fail).
void main() {
  Future<void> pump(
    WidgetTester t,
    RiderStatementRepository statements, {
    Locale locale = const Locale('en'),
    VoidCallback? onCallSupport,
  }) => pumpRider(
    t,
    Scaffold(
      body: RiderDoneView(statements: statements, onCallSupport: onCallSupport),
    ),
    locale: locale,
  );

  /// Every Text on screen, in tree order.
  List<String> texts(WidgetTester t) => [
    for (final w in t.widgetList<Text>(find.byType(Text)))
      if (w.data != null) w.data!,
  ];

  // ---- paging against a server model ----------------------------------

  group('paging: the rows are what the server holds, no gaps and no repeats', () {
    test('a refresh that lands while "see older" is open must not leave a gap',
        () async {
      final server = _ServerLedger(ids: [for (var i = 100; i >= 1; i--) i]);
      final vm = RiderDoneViewModel(statements: server, pageSize: 5);
      await vm.load();
      expect(vm.rows.map((r) => r.id), [100, 99, 98, 97, 96]);

      server.hold = Completer<void>();
      final older = vm.loadMore(); // asks before=96, answered 95..91, held
      await Future<void>.delayed(Duration.zero);
      server.hold = null;
      server.addNewer([103, 102, 101]);
      await vm.load(); // pull to refresh: first page is now 103..99
      server.release.complete();
      await older;

      final ids = vm.rows.map((r) => r.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'no repeated row');
      for (var i = 1; i < ids.length; i++) {
        expect(
          ids[i - 1] - ids[i],
          1,
          reason: 'rows $ids: a gap between ${ids[i - 1]} and ${ids[i]} is '
              'ledger the rider cannot see, on a screen that looks complete',
        );
      }
    });

    test('with nothing new, the same race happens to be harmless', () async {
      final server = _ServerLedger(ids: [for (var i = 100; i >= 1; i--) i]);
      final vm = RiderDoneViewModel(statements: server, pageSize: 5);
      await vm.load();
      server.hold = Completer<void>();
      final older = vm.loadMore();
      await Future<void>.delayed(Duration.zero);
      server.hold = null;
      await vm.load();
      server.release.complete();
      await older;
      final ids = vm.rows.map((r) => r.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('exactly one full page: "see older" goes away after an empty page',
        () async {
      final server = _ServerLedger(ids: [5, 4, 3, 2, 1]);
      final vm = RiderDoneViewModel(statements: server, pageSize: 5);
      await vm.load();
      expect(vm.hasMore, isTrue, reason: 'a full page might have more');
      await vm.loadMore();
      expect(vm.rows, hasLength(5));
      expect(vm.hasMore, isFalse);
      expect(vm.moreFailed, isFalse, reason: 'an empty page is not a failure');
    });

    test('the second page fails after the first succeeded: rows kept, retry works',
        () async {
      final server = _ServerLedger(ids: [for (var i = 12; i >= 1; i--) i]);
      final vm = RiderDoneViewModel(statements: server, pageSize: 5);
      await vm.load();
      server.failNext = true;
      await vm.loadMore();
      expect(vm.rows.map((r) => r.id), [12, 11, 10, 9, 8]);
      expect(vm.moreFailed, isTrue);
      expect(vm.hasMore, isTrue, reason: 'the button stays so a tap retries');
      expect(vm.status, RiderDoneStatus.ready, reason: 'not an error screen');
      await vm.loadMore();
      expect(vm.rows.map((r) => r.id), [12, 11, 10, 9, 8, 7, 6, 5, 4, 3]);
      expect(vm.moreFailed, isFalse);
    });

    test('a double tap on "see older" asks once', () async {
      final server = _ServerLedger(ids: [for (var i = 30; i >= 1; i--) i]);
      final vm = RiderDoneViewModel(statements: server, pageSize: 5);
      await vm.load();
      server.hold = Completer<void>();
      final a = vm.loadMore();
      final b = vm.loadMore();
      await Future<void>.delayed(Duration.zero);
      server.release.complete();
      await Future.wait([a, b]);
      expect(server.cursors.where((c) => c != null), hasLength(1));
      expect(vm.rows.map((r) => r.id).toSet().length, vm.rows.length);
    });
  });

  // ---- the moment that matters: owed 150, paid 150 ----------------------

  group('owed 150 and paid 150', () {
    // balance = collected - earned - handed_in + paid_out. Earned 150, nothing
    // collected, paid out 150: -150 + 150 = 0.
    RiderStatement paidInFull() => statement(
      balance: 0,
      earned: 15000,
      paidOut: 15000,
      rows: [
        ledgerRow(id: 2, kind: RiderLedgerKind.paidOut, amount: 15000),
        ledgerRow(id: 1, kind: RiderLedgerKind.earning, amount: -15000, code: 'MK-9'),
      ],
    );

    // The tag that used to spell the direction out under each row is gone:
    // Ali cut the talking on this screen, so the row's own word ("Paid out")
    // and its amount carry the meaning now, and the assertions below read
    // those instead.
    for (final (locale, square, paid) in [
      (const Locale('en'), "You're square", 'Paid out'),
      (const Locale('ar'), 'حسابك متساوي', 'استلمت من الشركة'),
    ]) {
      testWidgets('reads as settled, not as a loss (${locale.languageCode})',
          (t) async {
        await pump(t, FakeStatement(first: paidInFull()), locale: locale);
        final all = texts(t);
        expect(all, contains(square), reason: 'header says square');
        expect(find.byKey(const Key('rider_done_balance')), findsOneWidget);
        expect(
          (t.widget(find.byKey(const Key('rider_done_balance'))) as Text).data,
          '0',
        );
        expect(all.any((s) => s.contains(paid)), isTrue,
            reason: 'the payout row says who paid whom');
        // The balance is a magnitude with its direction in words, so it never
        // carries a minus. The Owes column may: a line that takes money off
        // what he owes says so with one, and that is the only thing telling a
        // credit from a debt on a row with no collection beside it.
        final balance =
            (t.widget(find.byKey(const Key('rider_done_balance'))) as Text).data!;
        expect(
          balance.startsWith('-') || balance.contains('\u2212'),
          isFalse,
          reason: 'the balance never carries a minus',
        );
        expect(all, isNot(contains('You owe the company')));
        expect(all, isNot(contains('The company owes you')));
      });
    }

    testWidgets('a payout and a hand-in of the same size never read the same',
        (t) async {
      await pump(
        t,
        FakeStatement(
          first: statement(
            balance: 0,
            rows: [
              ledgerRow(id: 2, kind: RiderLedgerKind.paidOut, amount: 15000),
              ledgerRow(id: 1, kind: RiderLedgerKind.handedIn, amount: -15000),
            ],
          ),
        ),
      );
      final all = texts(t);
      // The two rows are told apart by their own word, on the line that also
      // carries the time, and both print their magnitude with no minus in it.
      expect(all.where((s) => s.contains('Paid out')), hasLength(1));
      expect(all.where((s) => s.contains('Handed in')), hasLength(1));
      // The two rows of the same size no longer print the same figure: the
      // hand-in takes money off what he owes and carries a minus, the payout
      // adds to it and prints bare. Before this both printed 150, and only the
      // word on the line above told them apart - which is how a hand-in read as
      // another 150 owed.
      expect(all.where((s) => s == '150'), hasLength(1));
      expect(all.where((s) => s == '\u2212150'), hasLength(1));
      expect(
        all.where((s) => s.startsWith('-') || s.contains('\u2212')),
        hasLength(1),
        reason: 'one minus on the screen, and it is the hand-in',
      );
    });

    testWidgets('mutation: swapping the two settlement kinds changes the screen',
        (t) async {
      // the assertion above is only worth something if the swapped screen
      // fails it. Build the swapped screen and show that it does.
      await pump(
        t,
        FakeStatement(
          first: statement(
            rows: [
              ledgerRow(id: 2, kind: RiderLedgerKind.handedIn, amount: -15000),
              ledgerRow(id: 1, kind: RiderLedgerKind.paidOut, amount: 15000),
            ],
          ),
        ),
      );
      final order = [
        for (final s in texts(t))
          if (s.startsWith('Paid out')) 'Paid out'
          else if (s.startsWith('Handed in')) 'Handed in',
      ];
      expect(order, ['Handed in', 'Paid out'],
          reason: 'row order follows the kinds, so a swap is visible');
      expect(order, isNot(['Paid out', 'Handed in']));
    });
  });

  // ---- the header is the server's, never a sum of rows -------------------

  group('the header prints balance and only balance', () {
    testWidgets('rows that add up to something else do not move it', (t) async {
      await pump(
        t,
        FakeStatement(
          first: statement(
            balance: 15000,
            rows: [
              ledgerRow(id: 3, amount: 1000),
              ledgerRow(id: 2, amount: 1000),
              ledgerRow(id: 1, amount: 1000),
            ],
          ),
        ),
      );
      final shown =
          (t.widget(find.byKey(const Key('rider_done_balance'))) as Text).data;
      expect(shown, '150');
      expect(shown, isNot('30'), reason: 'the sum of the three rows');
    });

    for (final (balance, expected) in [
      (15000, '150'), (-25000, '250'), (100, '1'), (0, '0'), (123456, '1234.56'),
    ]) {
      testWidgets('balance $balance prints $expected', (t) async {
        await pump(t, FakeStatement(first: statement(balance: balance)));
        expect(
          (t.widget(find.byKey(const Key('rider_done_balance'))) as Text).data,
          expected,
        );
      });
    }

    testWidgets('mutation: a ten-times figure and a flipped sign are caught',
        (t) async {
      await pump(t, FakeStatement(first: statement(balance: 150000)));
      final shown =
          (t.widget(find.byKey(const Key('rider_done_balance'))) as Text).data;
      expect(shown, isNot('150'), reason: 'x10 must not pass the 150 check');
      expect(texts(t), contains('You owe the company'));
      expect(texts(t), isNot(contains('The company owes you')),
          reason: 'a flipped sign must not pass the owes-you check');
    });
  });

  // ---- what a positive balance gets --------------------------------------

  group('a rider who owes the company', () {
    testWidgets('is told so and is offered no settle line (current behaviour)',
        (t) async {
      await pump(
        t,
        FakeStatement(first: statement(balance: 20000)),
        onCallSupport: () {},
      );
      expect(texts(t), contains('You owe the company'));
      // Both directions get the same short action (Main, 8 Dec 2026): a rider
      // holding company money has to hand it in, a rider who is owed has to ask
      // for it, and neither needs a sentence explaining the figure above.
      expect(texts(t), contains('Call support'));
      expect(
        texts(t).any((s) => s.contains('To hand in') || s.contains('To settle')),
        isFalse,
        reason: 'the line is an action, not a sentence about the number',
      );
    });
  });

  // ---- failure states never print a number ------------------------------

  testWidgets('a failed first read prints no figure and no sign word', (t) async {
    await pump(t, FakeStatement(first: statement(), failFirst: true));
    expect(find.byKey(const Key('rider_done_balance')), findsNothing);
    expect(texts(t), isNot(contains("You're square")));
    expect(find.text('Try again'), findsOneWidget);
  });
}

/// A server with a ledger of row ids, newest first. Answers pages by keyset
/// (id < before), like rider_statement. [hold] makes an answer wait: the page
/// is computed when asked and delivered when [release] completes, which is how
/// a slow network behaves.
class _ServerLedger implements RiderStatementRepository {
  _ServerLedger({required List<int> ids}) : _ids = [...ids];

  final List<int> _ids;
  Completer<void>? hold;
  final release = Completer<void>();
  bool failNext = false;
  final cursors = <int?>[];

  void addNewer(List<int> newer) => _ids.insertAll(0, newer);

  @override
  Future<RiderStatement> load({int limit = 20, int? before}) async {
    cursors.add(before);
    if (failNext) {
      failNext = false;
      throw Exception('offline');
    }
    final page = [
      for (final id in _ids)
        if (before == null || id < before) id,
    ].take(limit).toList();
    final answer = statement(
      rows: [for (final id in page) ledgerRow(id: id)],
    );
    if (hold != null) {
      await release.future;
    }
    return answer;
  }
}
