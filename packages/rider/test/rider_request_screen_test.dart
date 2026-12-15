import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';

/// The request screen, in both languages: what it says for each row the account
/// can hold, that a request needs a phone number before it can be sent, and
/// that the only writes it makes are ask and cancel.
class _Requests implements RiderRequestRepository {
  _Requests({
    this.state = RiderRequestState.none,
    this.phone = '01000000001',
    this.requestedAt,
    this.decidedAt,
  });

  RiderRequestState state;
  String? phone;
  DateTime? requestedAt;
  DateTime? decidedAt;
  String? generation = 'gen-0001';
  Object? error;
  Object? readError;
  int asks = 0;
  int cancels = 0;

  @override
  Future<RiderRequestSnapshot> read() async {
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
    return state = RiderRequestState.requested;
  }

  @override
  Future<void> cancel({required String generation}) async {
    cancels++;
    final fail = error;
    if (fail != null) throw fail;
    state = RiderRequestState.none;
  }
}

/// Two frames: the state change lands in a microtask, and the second frame
/// draws it.
Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  setUpAll(loadBrandFonts);

  Future<void> open(
    WidgetTester t,
    _Requests requests, {
    Locale locale = const Locale('en'),
    Future<void> Function()? onAddPhone,
  }) => pumpRider(
    t,
    RiderRequestScreen(repository: requests, onAddPhone: onAddPhone),
    locale: locale,
  );

  testWidgets('a customer who never asked is told the work and offered the '
      'request', (t) async {
    final requests = _Requests();
    await open(t, requests);
    await _settle(t);
    expect(find.text('Deliver with Marketak'), findsOneWidget);
    expect(find.text('Deliver orders in your city'), findsOneWidget);
    expect(
      find.text('You collect cash at the door and hand it in'),
      findsOneWidget,
    );
    expect(
      find.text('You pick the orders you take from the open list'),
      findsOneWidget,
    );
    expect(
      find.text(
        "You start a shift when you're ready and finish it when you want",
      ),
      findsOneWidget,
    );
    expect(find.text('Send request'), findsOneWidget);
    expect(requests.asks, 0);
  });

  testWidgets('sending says the request is with the team and asks once', (
    t,
  ) async {
    final requests = _Requests();
    await open(t, requests);
    await _settle(t);
    await t.tap(find.text('Send request'));
    await _settle(t);
    expect(requests.asks, 1);
    expect(find.text('Your request is with the team'), findsOneWidget);
    expect(find.text('Send request'), findsNothing);
  });

  testWidgets('a request needs a phone number, and the screen says so', (
    t,
  ) async {
    final requests = _Requests(phone: null);
    await open(t, requests, onAddPhone: () async {});
    await _settle(t);
    expect(
      find.text('We need a phone number to call you about your request'),
      findsOneWidget,
    );
    expect(find.text('Add your phone number'), findsOneWidget);
    await t.tap(find.text('Send request'));
    await _settle(t);
    expect(
      requests.asks,
      0,
      reason: 'the button is off until there is a number',
    );
  });

  testWidgets('with no profile screen to open, the notice stands alone', (
    t,
  ) async {
    await open(t, _Requests(phone: null));
    await _settle(t);
    expect(
      find.text('We need a phone number to call you about your request'),
      findsOneWidget,
    );
    expect(find.text('Add your phone number'), findsNothing);
  });

  testWidgets('adding the number opens the profile and reads the row again', (
    t,
  ) async {
    final requests = _Requests(phone: null);
    var opened = 0;
    await open(
      t,
      requests,
      onAddPhone: () async {
        opened++;
        requests.phone = '01000000009';
      },
    );
    await _settle(t);
    await t.tap(find.text('Add your phone number'));
    await _settle(t);
    expect(opened, 1);
    expect(find.text('Add your phone number'), findsNothing);
    await t.tap(find.text('Send request'));
    await _settle(t);
    expect(requests.asks, 1);
  });

  testWidgets(
    'a waiting request shows when it was sent and can be taken back',
    (t) async {
      final requests = _Requests(
        state: RiderRequestState.requested,
        requestedAt: DateTime(2026, 12, 15),
      );
      await open(t, requests);
      await _settle(t);
      expect(find.text('Your request is with the team'), findsOneWidget);
      expect(
        find.text(
          "The team reviews every request. We'll tell you when it's decided",
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Sent'), findsOneWidget);
      await t.tap(find.text('Cancel request'));
      await _settle(t);
      expect(find.text('Cancel your request?'), findsOneWidget);
      expect(find.text('You can send it again any time'), findsOneWidget);
      // the dialog's own button is the last one on screen
      await t.tap(find.text('Cancel request').last);
      await _settle(t);
      expect(requests.cancels, 1);
      expect(find.text('Send request'), findsOneWidget);
    },
  );

  testWidgets('a refused request can be sent again', (t) async {
    final requests = _Requests(
      state: RiderRequestState.rejected,
      decidedAt: DateTime.now().subtract(const Duration(days: 3)),
    );
    await open(t, requests);
    await _settle(t);
    expect(find.text("Your request wasn't approved"), findsOneWidget);
    expect(
      find.text('If something changes, you can ask again'),
      findsOneWidget,
    );
    expect(find.textContaining('Decided'), findsOneWidget);
    await t.tap(find.text('Ask again'));
    await _settle(t);
    expect(requests.asks, 1);
    expect(find.text('Your request is with the team'), findsOneWidget);
  });

  testWidgets(
    'a stopped rider is told the team turns it back on, with no way to ask',
    (t) async {
      final requests = _Requests(state: RiderRequestState.revoked);
      await open(t, requests);
      await _settle(t);
      expect(find.text('Your rider access is off'), findsOneWidget);
      expect(
        find.text('Only the team can turn it back on. Contact support'),
        findsOneWidget,
      );
      expect(find.text('Ask to turn it back on'), findsNothing);
      expect(find.text('Send request'), findsNothing);
      expect(requests.asks, 0);
    },
  );

  testWidgets(
    'a fresh refusal says when it may ask again and holds the button',
    (t) async {
      final requests = _Requests(
        state: RiderRequestState.rejected,
        decidedAt: DateTime.now().subtract(const Duration(hours: 2)),
      );
      await open(t, requests);
      await _settle(t);
      expect(
        find.text("You can ask again a day after the team's answer"),
        findsOneWidget,
      );
      await t.tap(find.text('Ask again'));
      await _settle(t);
      expect(requests.asks, 0, reason: 'the cooldown holds the button');
    },
  );

  testWidgets('an approved rider has nothing to ask', (t) async {
    await open(t, _Requests(state: RiderRequestState.approved));
    await _settle(t);
    expect(find.text('Rider mode'), findsOneWidget);
    expect(find.text('Open your rider app'), findsOneWidget);
    expect(find.text('Send request'), findsNothing);
  });

  testWidgets('a failed read offers a retry', (t) async {
    final requests = _Requests()..readError = Exception('offline');
    await open(t, requests);
    await _settle(t);
    expect(find.text("Couldn't load your request"), findsOneWidget);
    requests.readError = null;
    await t.tap(find.text('Try again'));
    await _settle(t);
    expect(find.text('Deliver orders in your city'), findsOneWidget);
  });

  testWidgets('the Arabic screen, in the app voice', (t) async {
    final requests = _Requests();
    await open(t, requests, locale: const Locale('ar'));
    await _settle(t);
    expect(find.text('وصّل مع ماركتك'), findsOneWidget);
    expect(find.text('وصّل طلبات في مدينتك'), findsOneWidget);
    expect(find.text('بتلم الكاش من العميل وبتسلّمه'), findsOneWidget);
    await t.tap(find.text('ابعت الطلب'));
    await _settle(t);
    expect(find.text('طلبك عند الفريق'), findsOneWidget);
    expect(requests.asks, 1);
  });

  testWidgets('the Arabic phone notice and its button', (t) async {
    await open(
      t,
      _Requests(phone: null),
      locale: const Locale('ar'),
      onAddPhone: () async {},
    );
    await _settle(t);
    expect(find.text('محتاجين رقم تليفون نكلمك عليه'), findsOneWidget);
    expect(find.text('ضيف رقمك'), findsOneWidget);
  });

  // One screen per test on purpose: a second pumpWidget of the same widget
  // type in the same slot keeps the State it already built, so initState never
  // runs again and the screen goes on showing the first repository's row. A
  // refused row in the same test as the empty one asked for the refusal copy
  // and found nothing, which is this, not a missing title.
  testWidgets('the Arabic copy for a refused request', (t) async {
    await open(
      t,
      _Requests(state: RiderRequestState.rejected),
      locale: const Locale('ar'),
    );
    await _settle(t);
    expect(find.text('طلبك ما اتوافقش عليه'), findsOneWidget);
    expect(find.text('اطلب تاني'), findsOneWidget);
  });
}
