// The App Review demo take: the real customer app, walking home -> shop ->
// menu -> add to basket -> basket -> checkout -> order placed at human pace.
//
// This file is built as the app's ENTRYPOINT and launched by simctl:
//
//   flutter build ios --simulator --debug -t integration_test/video_take_test.dart
//   xcrun simctl install  <sim> build/ios/iphonesimulator/Runner.app
//   xcrun simctl launch   <sim> com.jaylak.mobile
//
// Nothing here is run by `flutter test`, because that command reinstalls the app
// immediately before launching it, and the install is what takes the
// Simulator's notification answer with it. One install, then launches.
//
// It runs three times against that one install, and decides which run it is
// from the markers on the device:
//
//   launch 1, no `warm.done`: sign the seeded customer in, leave the session on
//     the device, write `warm.done`, stop. Off camera, no UI to film.
//   launch 2, `warm.done`: settle the home, write `ready`, wait for the
//     runner's `go`, walk the customer flow, write `done`.
//   launch 3, `warm.done` and `done`: the rider half: the same account becomes
//     a rider with the access code, goes on shift, takes the order the customer
//     half placed and swipes it through to delivered, writes `rider.done`.
//
// The runner starts the recorder between `ready`/`rider.ready` and
// `go`/`rider.go`, so each recording opens on the settled screen with no dead
// time at the head.
import 'dart:convert';
import 'dart:io';

import 'package:cart/cart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/features/profile/profile_wiring.dart' show appLocale;
import 'package:mobile/features/rider/rider_wiring.dart'
    show riderSide, riderApproved;
import 'package:mobile/main.dart' as app;
import 'package:notifications/notifications.dart';
import 'package:http/http.dart' as http;
import 'package:rider/rider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The words on screen right now, so a stuck run says what it saw.
String visibleText(WidgetTester tester) {
  final out = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final text = widget.data ?? widget.textSpan?.toPlainText();
    if (text != null && text.trim().isNotEmpty) out.add(text.trim());
  }
  return out.join(' | ');
}

void say(String message) {
  // The job reads this log to know how far a take got.
  // ignore: avoid_print
  print('VIDEO: $message');
}

/// The access code the seed mints for this take; the rider half types it.
const riderCode = String.fromEnvironment('E2E_RIDER_CODE');

/// What the take types into the search box: the shop's first word.
final searchQuery = shopName.split(' ').first;

/// The shop the take orders from; the job seeds it and passes its name.
const shopName = String.fromEnvironment('E2E_SHOP_NAME', defaultValue: 'Nour Kitchen');

/// Pumps until [finder] matches, or fails with what was on screen.
Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  String what = 'widget',
  Duration timeout = const Duration(seconds: 45),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (finder.evaluate().isNotEmpty) {
      say('saw $what');
      return;
    }
    await tester.pump(const Duration(milliseconds: 250));
  }
  say('TIMEOUT waiting for $what; screen said: ${visibleText(tester)}');
  fail('timed out waiting for $what');
}

Future<void> tapFinder(WidgetTester tester, Finder finder, {String what = 'widget'}) async {
  await waitFor(tester, finder, what: what);
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(finder.first, warnIfMissed: false);
  await hold(tester, 700);
}

Future<void> tapText(WidgetTester tester, String text, {String? what}) =>
    tapFinder(tester, find.text(text), what: what ?? '"$text"');

/// The runner and the app talk through files in the app's own container: the
/// one place both of them can reach, so the handshake needs no log scraping and
/// no fixed sleep. Both directories the container offers are used, because
/// which one the OS reports is not worth betting a run on.
List<Directory> get _markerDirs {
  final dirs = <Directory>[Directory.systemTemp];
  final home = Platform.environment['HOME'];
  if (home != null && home.isNotEmpty) {
    dirs.add(Directory('$home/Documents'));
  }
  return dirs;
}

Future<void> mark(String name, [String body = '']) async {
  for (final dir in _markerDirs) {
    try {
      if (!dir.existsSync()) dir.createSync(recursive: true);
      await File('${dir.path}/$name').writeAsString(body);
    } on Object catch (e) {
      say('could not write marker $name in ${dir.path}: $e');
    }
  }
}

bool hasMarker(String name) =>
    _markerDirs.any((d) => File('${d.path}/$name').existsSync());

/// Waits for a marker the runner writes, or gives up and says so.
Future<bool> waitForMarker(
  String name, {
  Duration timeout = const Duration(seconds: 120),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (hasMarker(name)) return true;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  say('TIMEOUT waiting for the runner to write $name');
  return false;
}

/// Real elapsed time, not pumped frames: the video is watched by a person, so
/// a screen has to be on it for as long as it looks like it is.
Future<void> hold(WidgetTester tester, int ms) async {
  final end = DateTime.now().add(Duration(milliseconds: ms));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> step(WidgetTester tester, String name, int holdMs) async {
  say('step: $name');
  await mark('step', name);
  await hold(tester, holdMs);
}

/// Signs the seeded customer in and leaves the session on the device. This is
/// the one leg that cannot be filmed (the app's only ways in are Google and
/// Apple, and Google leaves for the system browser), so it happens before the
/// camera and the next launch opens already signed in.
Future<void> warmUp(WidgetTester tester) async {
  const email = String.fromEnvironment('E2E_CUSTOMER_EMAIL');
  const password = String.fromEnvironment('E2E_CUSTOMER_PASSWORD');
  expect(email, isNotEmpty, reason: 'the job passes the seeded customer');
  expect(password, isNotEmpty, reason: 'the job passes the seeded password');

  app.main();
  // the login screen is up once a button renders, which means main() got as
  // far as starting the Supabase client
  final button = find.byType(FilledButton);
  for (var i = 0; i < 120; i++) {
    if (button.evaluate().isNotEmpty) break;
    await hold(tester, 250);
  }
  say('login screen up: ${visibleText(tester)}');

  // The runner's network drops connections now and then, and a sign-in that
  // dies on a closed socket would fail the whole take before it started. Try
  // again, and say what each attempt said.
  Object? lastError;
  for (var attempt = 1; attempt <= 5; attempt++) {
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      lastError = null;
      break;
    } on Object catch (e) {
      lastError = e;
      say('sign-in attempt $attempt failed: $e');
      await hold(tester, 3000);
    }
  }
  expect(lastError, isNull, reason: 'sign-in kept failing: $lastError');
  final session = Supabase.instance.client.auth.currentSession;
  expect(session, isNotNull, reason: 'the password grant must leave a session');
  say('signed in as ${session!.user.email}');
  // let the client write the session to the device before the process ends
  await hold(tester, 6000);
  await mark('warm.done', session.user.email ?? '');
  say('warm-up done');
}


/// The menu is fetched page by page, and a scroll can land on a page the
/// runner's network dropped. The app says so and offers Try again; take it,
/// rather than film an offline card. Returns false when it could not recover.
Future<bool> recover(WidgetTester tester, CatalogLocalizations catalog) async {
  for (var i = 0; i < 4; i++) {
    final retry = find.text(catalog.retry);
    if (retry.evaluate().isEmpty) return true;
    say('the screen went offline; tapping Try again');
    await tester.tap(retry.last, warnIfMissed: false);
    await hold(tester, 2500);
  }
  return find.text(catalog.retry).evaluate().isEmpty;
}


/// Signs in over the auth API and returns the access token: the kitchen leg is
/// not on screen, so it is done the way its dashboard does it.
Future<String> passwordSignIn(String email, String password) async {
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final res = await http.post(
    Uri.parse('$url/auth/v1/token?grant_type=password'),
    headers: {'apikey': key, 'Content-Type': 'application/json'},
    body: jsonEncode({'email': email, 'password': password}),
  );
  if (res.statusCode >= 300) {
    fail('password sign-in for $email failed ${res.statusCode}: ${res.body}');
  }
  return (jsonDecode(res.body) as Map<String, dynamic>)['access_token'] as String;
}

Future<dynamic> rpc(String name, Map<String, dynamic> params, String token) async {
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final res = await http.post(
    Uri.parse('$url/rest/v1/rpc/$name'),
    headers: {
      'apikey': key,
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    },
    body: jsonEncode(params),
  );
  if (res.statusCode >= 300) fail('$name failed ${res.statusCode}: ${res.body}');
  return res.body.isEmpty ? null : jsonDecode(res.body);
}

/// The newest order this customer placed, and the parts the kitchen works.
Future<List<String>> latestOrderParts(String token) async {
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final res = await http.get(
    Uri.parse(
      '$url/rest/v1/orders?select=id,order_parts(id)&order=placed_at.desc&limit=1',
    ),
    headers: {'apikey': key, 'Authorization': 'Bearer $token'},
  );
  if (res.statusCode >= 300) fail('reading the order failed ${res.statusCode}');
  final rows = jsonDecode(res.body) as List<dynamic>;
  if (rows.isEmpty) fail('no order was placed');
  final parts = (rows.first as Map<String, dynamic>)['order_parts'] as List<dynamic>;
  return parts.map((p) => (p as Map<String, dynamic>)['id'] as String).toList();
}

/// Like [rpc], but hands back the error body instead of failing, so the caller
/// can accept one refusal it expects.
Future<String> rpcRefusal(
  String name,
  Map<String, dynamic> params,
  String token,
) async {
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final res = await http.post(
    Uri.parse('$url/rest/v1/rpc/$name'),
    headers: {
      'apikey': key,
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    },
    body: jsonEncode(params),
  );
  return res.statusCode >= 300 ? res.body : '';
}

/// The kitchen accepts the order and marks it ready, part by part. Off camera:
/// the video has no vendor dashboard in it.
Future<void> kitchenAccepts(List<String> partIds) async {
  const email = String.fromEnvironment('E2E_VENDOR_EMAIL');
  const password = String.fromEnvironment('E2E_VENDOR_PASSWORD');
  final token = await passwordSignIn(email, password);
  for (final id in partIds) {
    // A part with nothing to prepare is already accepted at placement (0119),
    // so "not_new" means the order was accepted without the vendor's tap.
    final refusal = await rpcRefusal(
      'vendor_order_action',
      {'p_part_id': id, 'p_action': 'accept'},
      token,
    );
    if (refusal.isNotEmpty && !refusal.contains('vendor_order:not_new')) {
      fail('vendor_order_action accept failed: $refusal');
    }
    await rpc('vendor_order_action', {'p_part_id': id, 'p_action': 'ready'}, token);
  }
  say('kitchen accepted and readied ${partIds.length} part(s)');
}

/// Taps a row by its label, and says which copy it hit: a route the take has
/// moved past stays in the tree, and its centre is where the finger goes.
Future<void> tapRow(WidgetTester tester, String label, {String? what}) async {
  final all = find.text(label);
  await waitFor(tester, all, what: what ?? '"$label"');
  final live = all.hitTestable();
  say('"$label": ${all.evaluate().length} in the tree, '
      '${live.evaluate().length} on screen');
  await tester.ensureVisible(all.last);
  await hold(tester, 300);
  final target = live.evaluate().isNotEmpty ? live.last : all.last;
  await tester.tapAt(tester.getCenter(target));
  await hold(tester, 900);
}

/// The rider's action bars are swipes, not taps.
Future<void> swipeUp(WidgetTester tester, String label) async {
  await waitFor(tester, find.text(label), what: '"$label" swipe');
  await hold(tester, 600);
  final bar = find.byType(AppSwipeConfirm);
  if (bar.evaluate().isNotEmpty) {
    await tester.drag(bar.first, const Offset(600, 0));
  } else {
    await tester.drag(find.text(label).first, const Offset(600, 0));
  }
  await hold(tester, 2200);
}

/// The take. Everything before the first frame of the video is setup: the
/// recording starts once the home is settled and this run says `ready`.
Future<void> take(WidgetTester tester) async {
  app.main();
  appLocale.value = const Locale('en');

  // A restored session can come back on the rider side; this is the customer's
  // take, so put the app back on the customer side first.
  for (var i = 0; i < 40; i++) {
    if (find.byType(RiderHomeScreen).evaluate().isNotEmpty) {
      say('opened on the rider side; switching to the customer');
      await riderSide.choose(RiderSide.customer);
      break;
    }
    if (find.byType(HomeScreen).evaluate().isNotEmpty) break;
    await hold(tester, 250);
  }
  await waitFor(
    tester,
    find.byType(HomeScreen),
    what: 'customer home (signed in)',
    timeout: const Duration(seconds: 120),
  );
  say(
    'session on this device: '
    '${Supabase.instance.client.auth.currentSession?.user.email ?? "none"}',
  );

  // The push explanation sheet is shown only while the OS still calls the
  // permission "not asked", and it lands over the home. The runner writes the
  // answer before the first launch, but the write does not always take: ask the
  // app what it can actually see. If it still says "not asked", ask the runner
  // to write it again once and wait for the answer to land. This is all off
  // camera. If the app never sees an answer the take stops here: continuing
  // would put the system prompt on camera.
  var permission = await FirebasePushGateway().permission();
  if (permission == PushPermission.notAsked) {
    say('the app still sees notifications as not asked; asking the runner to '
        'write the answer again');
    await mark('need.notifications');
    final end = DateTime.now().add(const Duration(seconds: 90));
    while (DateTime.now().isBefore(end) &&
        permission == PushPermission.notAsked) {
      await hold(tester, 1000);
      permission = await FirebasePushGateway().permission();
    }
    for (final dir in _markerDirs) {
      try {
        final file = File('${dir.path}/need.notifications');
        if (file.existsSync()) file.deleteSync();
      } on Object catch (e) {
        say('could not clear need.notifications in ${dir.path}: $e');
      }
    }
  }
  say('notification permission as the app sees it: $permission');
  if (permission == PushPermission.notAsked) {
    await mark('fail', 'the app never saw a notification answer');
    fail('refusing to roll the camera with the notification prompt unanswered');
  }

  final context = tester.element(find.byType(HomeScreen));
  final catalog = CatalogLocalizations.of(context);
  final cartL10n = CartLocalizations.of(context);

  // The offer sheet can cover the home on restore. It closes with one word and
  // is closed before the camera; the push explanation is NOT answered here,
  // because answering it would raise the system prompt on camera. It only
  // appears when the Simulator's notification answer is missing, which is a
  // fault this run reports rather than works around.
  for (var i = 0; i < 6; i++) {
    final close = find.text(catalog.offerClose);
    if (close.evaluate().isEmpty) break;
    await tester.tap(close.last, warnIfMissed: false);
    await hold(tester, 1200);
    say('closed an overlay; screen: ${visibleText(tester)}');
  }
  if (find.text('Continue').evaluate().isNotEmpty) {
    say('WARNING: the push explanation is still up, so the Simulator has no '
        'notification answer: the system prompt would land on camera');
    await mark('warn', 'push sheet up: notification answer missing');
  }
  await tapText(tester, catalog.navHome, what: 'the Home tab');
  await hold(tester, 1500);
  await waitFor(
    tester,
    find.text(shopName),
    what: 'the shop on the home',
    timeout: const Duration(seconds: 40),
  );

  // The newest-offer sheet is fetched after the home draws, so it lands a
  // second or two later, not on the first check. Close it, and only believe it
  // is gone after several clear checks in a row: one clean frame is what put a
  // promo sheet over the head of the last take.
  var clear = 0;
  for (var i = 0; i < 40 && clear < 12; i++) {
    // The explanation sheet is up already if the app showed it before the
    // answer landed. With the answer written, its button returns at once and
    // no system prompt appears; without the answer, tapping it would raise
    // one on camera, so it is only tapped when the app can see the answer.
    final cont = find.text('Continue');
    if (cont.evaluate().isNotEmpty && permission != PushPermission.notAsked) {
      say('closing the push explanation; the answer is already written');
      await tester.tap(cont.last, warnIfMissed: false);
      await hold(tester, 1500);
      clear = 0;
      continue;
    }
    final close = find.text(catalog.offerClose);
    if (close.evaluate().isNotEmpty) {
      await tester.tap(close.last, warnIfMissed: false);
      await hold(tester, 800);
      clear = 0;
      say('closed the offer sheet; screen: ${visibleText(tester)}');
      continue;
    }
    clear++;
    await hold(tester, 400);
  }
  say('home is clear ($clear clean checks); screen: ${visibleText(tester)}');
  if (clear < 12) {
    say('WARNING: the home never settled');
    await mark('warn', 'the home never settled before the camera');
  }

  // Everything from here is on camera. Say we are ready, then wait for the
  // runner to start the recorder.
  await mark('ready');
  say('ready; waiting for the camera');
  if (!await waitForMarker('go', timeout: const Duration(seconds: 120))) {
    await mark('fail', 'no go from the runner');
    fail('the runner never said go');
  }
  say('camera rolling');

  // Belt and braces: if the offer sheet somehow lands after the checks above,
  // one tap on its Close is the least bad thing on camera, and the marker says
  // it happened.
  final late = find.text(catalog.offerClose);
  if (late.evaluate().isNotEmpty) {
    say('WARNING: the offer sheet was up when the camera rolled');
    await mark('warn', 'offer sheet closed on camera');
    await tester.tap(late.last, warnIfMissed: false);
    await hold(tester, 1200);
  }

  // ---- home -------------------------------------------------------------
  await step(tester, 'home', 5000);

  // ---- search -----------------------------------------------------------
  // The box on the home, a name typed into it, and the shop opened from what
  // comes back: the search is doing real work in the video, not decorating it.
  final box = find.text(catalog.searchHint);
  if (box.evaluate().isNotEmpty) {
    await tester.tap(box.first, warnIfMissed: false);
  } else {
    await tapFinder(tester, find.byType(TextField).first, what: 'the search box');
  }
  await hold(tester, 1800);
  final field = find.byType(TextField);
  await waitFor(tester, field, what: 'the search field');
  await tester.enterText(field.first, searchQuery);
  await hold(tester, 2500);
  say('search results for "$searchQuery": ${visibleText(tester)}');
  await step(tester, 'search results', 5000);

  var opened = false;
  final hit = find.text(shopName);
  if (hit.evaluate().isNotEmpty) {
    await tester.tap(hit.last, warnIfMissed: false);
    await hold(tester, 2500);
    opened = find.byType(VendorScreen).evaluate().isNotEmpty;
    say('opened from the results: $opened');
  }
  if (!opened) {
    // the results are tiles rather than words; try the rows themselves
    for (final dy in <double>[300, 380, 460]) {
      await tester.tapAt(Offset(200, dy));
      await hold(tester, 2200);
      if (find.byType(VendorScreen).evaluate().isNotEmpty) {
        opened = true;
        say('opened by tapping the results at y=$dy');
        break;
      }
    }
  }
  if (!opened) {
    // last resort, so the take still finishes: back to the home, open the card
    say('WARNING: could not open the shop from the search results');
    await mark('warn', 'the search results did not open the shop');
    await tester.pageBack();
    await hold(tester, 1500);
    await waitFor(tester, find.byType(HomeScreen), what: 'the home again');
    Finder cardFor(Finder of) => find.ancestor(
      of: of,
      matching: find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'VendorCard',
      ),
    );
    for (final entry in <String, Finder>{
      'the last card (the vertical list)': cardFor(find.text(shopName).last),
      'the first card (the shelf)': cardFor(find.text(shopName).first),
      'the last word': find.text(shopName).last,
    }.entries) {
      if (entry.value.evaluate().isEmpty) continue;
      await tester.ensureVisible(entry.value);
      await hold(tester, 500);
      await tester.tapAt(tester.getRect(entry.value).center);
      await hold(tester, 2500);
      opened = find.byType(VendorScreen).evaluate().isNotEmpty;
      if (opened) break;
    }
  }
  if (!opened) {
    say('could not open the shop; screen: ${visibleText(tester)}');
    await mark('fail', 'the shop did not open');
    fail('could not open the shop');
  }
  await waitFor(
    tester,
    find.byType(VendorScreen),
    what: 'the menu',
    timeout: const Duration(seconds: 30),
  );
  await step(tester, 'the shop', 4500);

  // ---- the menu ---------------------------------------------------------
  await step(tester, 'menu', 4000);
  await tester.dragFrom(const Offset(200, 620), const Offset(0, -320));
  await step(tester, 'menu scroll 1', 3500);
  if (!await recover(tester, catalog)) {
    say('could not get the menu back online');
    await mark('fail', 'the menu stayed offline');
    fail('the menu stayed offline');
  }
  await tester.dragFrom(const Offset(200, 620), const Offset(0, -320));
  await step(tester, 'menu scroll 2', 3000);
  if (!await recover(tester, catalog)) {
    say('could not get the menu back online');
    await mark('fail', 'the menu stayed offline');
    fail('the menu stayed offline');
  }

  // ---- a dish in the basket --------------------------------------------
  if (!await recover(tester, catalog)) {
    say('could not get the menu back online before adding');
    await mark('fail', 'the menu stayed offline');
    fail('the menu stayed offline');
  }
  final add = find.byKey(const ValueKey('add'));
  await waitFor(tester, add, what: 'an add button');
  await tester.ensureVisible(add.first);
  await hold(tester, 800);
  await tester.tapAt(tester.getCenter(add.first));
  await step(tester, 'added a dish', 2500);
  await tester.dragFrom(const Offset(200, 620), const Offset(0, -260));
  await step(tester, 'menu scroll 3', 2500);
  if (!await recover(tester, catalog)) {
    say('could not get the menu back online');
    await mark('fail', 'the menu stayed offline');
    fail('the menu stayed offline');
  }
  await tester.dragFrom(const Offset(200, 620), const Offset(0, -300));
  await hold(tester, 600);
  final addAgain = find.byKey(const ValueKey('add'));
  if (addAgain.evaluate().isNotEmpty) {
    await tester.ensureVisible(addAgain.first);
    await hold(tester, 600);
    // ensureVisible can park the row's button on the bottom edge, under the
    // basket bar, where the tap hits nothing. Nudge the list up first.
    if (tester.getCenter(addAgain.first).dy > 680) {
      await tester.dragFrom(const Offset(200, 620), const Offset(0, -160));
      await hold(tester, 600);
    }
    await tester.tapAt(tester.getCenter(addAgain.first));
    await hold(tester, 1200);
    if (find.textContaining('2 items').evaluate().isEmpty) {
      await tester.dragFrom(const Offset(200, 620), const Offset(0, -180));
      await hold(tester, 600);
      final retry = find.byKey(const ValueKey('add'));
      if (retry.evaluate().isNotEmpty) {
        await tester.tapAt(tester.getCenter(retry.first));
        await hold(tester, 1200);
      }
    }
    say(
      find.textContaining('2 items').evaluate().isNotEmpty
          ? 'the second dish landed'
          : 'the second add missed; the basket keeps one item',
    );
  }
  await step(tester, 'added a second dish', 3000);

  // ---- the basket -------------------------------------------------------
  // A real menu is longer than the demo kitchen's, so the cover's cart button
  // has scrolled away by the time the basket is full. The bar at the bottom
  // does not scroll: use it, and keep the header button for a menu short
  // enough that nothing moved.
  await hold(tester, 800);
  final bar = find.text(catalog.viewCart);
  if (bar.evaluate().isNotEmpty) {
    say('opening the basket from the bar');
    await tester.tap(bar.last, warnIfMissed: false);
  } else {
    await tapFinder(tester, find.byType(AppCartButton), what: 'the basket');
  }
  await waitFor(tester, find.byType(CartScreen), what: 'the basket screen');
  await step(tester, 'basket', 9000);
  await tester.dragFrom(const Offset(200, 620), const Offset(0, -240));
  await step(tester, 'basket read', 2500);

  // ---- place it ---------------------------------------------------------
  await tapFinder(
    tester,
    find.textContaining(cartL10n.placeOrderPlain),
    what: 'Place order',
  );
  await waitFor(
    tester,
    find.textContaining(cartL10n.orderPlacedTitle.replaceAll('!', '')),
    what: 'the placed state',
    timeout: const Duration(seconds: 60),
  );
  await step(tester, 'order placed', 6000);

  // ---- tracking ---------------------------------------------------------
  // The order exists, and this screen is where the app proves it: the status,
  // the number, the shop, the rider. It is the last thing on the video.
  await tapText(tester, cartL10n.orderPlacedTrack, what: 'Track your order');
  await hold(tester, 2500);
  await step(tester, 'tracking', 16000);

  say('finished: ${visibleText(tester)}');
  await mark('done');
}


/// The rider half: the same account turns itself into a rider with an access
/// code, goes on shift, takes the order the customer half placed, and swipes it
/// through to delivered. Everything before `rider.ready` is off camera.
Future<void> riderTake(WidgetTester tester) async {
  app.main();
  appLocale.value = const Locale('en');

  for (var i = 0; i < 40; i++) {
    if (find.byType(HomeScreen).evaluate().isNotEmpty) break;
    await hold(tester, 250);
  }
  await waitFor(
    tester,
    find.byType(HomeScreen),
    what: 'the customer home',
    timeout: const Duration(seconds: 120),
  );

  // The kitchen accepts the order the first half placed, the way its dashboard
  // would. Without it the order never reaches the rider pool.
  final token = Supabase.instance.client.auth.currentSession!.accessToken;
  final parts = await latestOrderParts(token);
  await kitchenAccepts(parts);

  final context = tester.element(find.byType(HomeScreen));
  final catalog = CatalogLocalizations.of(context);
  final riderL10n = RiderLocalizations.of(context);

  // the offer sheet, if it landed, and the push explanation: off camera
  for (var i = 0; i < 10; i++) {
    final close = find.text(catalog.offerClose);
    final cont = find.text('Continue');
    if (close.evaluate().isNotEmpty) {
      await tester.tap(close.last, warnIfMissed: false);
      await hold(tester, 1000);
      continue;
    }
    if (cont.evaluate().isNotEmpty) break;
    await hold(tester, 400);
  }
  if (find.text('Continue').evaluate().isNotEmpty) {
    say('WARNING: the push explanation is up for the rider half');
    await mark('warn', 'push sheet up on the rider half');
  }

  await mark('rider.ready');
  say('rider half ready; waiting for the camera');
  if (!await waitForMarker('rider.go', timeout: const Duration(seconds: 120))) {
    await mark('fail', 'no rider go from the runner');
    fail('the runner never said go for the rider half');
  }
  say('camera rolling (rider)');

  // ---- profile: become a rider -----------------------------------------
  await step(tester, 'rider profile', 3000);
  await tapText(tester, catalog.navProfile, what: 'the Profile tab');
  await step(tester, 'rider profile open', 3500);

  final requestRow = find.text(riderL10n.riderRequestRowTitle);
  for (var i = 0; i < 20 && requestRow.evaluate().isEmpty; i++) {
    await hold(tester, 250);
  }
  if (requestRow.evaluate().isEmpty) {
    await tester.dragFrom(const Offset(200, 620), const Offset(0, -300));
    await hold(tester, 800);
  }
  if (requestRow.evaluate().isNotEmpty &&
      find.text(riderL10n.riderModeLabel).evaluate().isEmpty) {
    await tapText(tester, riderL10n.riderRequestRowTitle,
        what: 'Deliver with Marketak');
    await hold(tester, 1800);
    final codeField = find.byType(TextField);
    if (codeField.evaluate().isEmpty) {
      await tester.dragFrom(const Offset(200, 620), const Offset(0, -300));
      await hold(tester, 800);
    }
    await waitFor(tester, codeField, what: 'the access code field');
    await tester.ensureVisible(codeField.first);
    await hold(tester, 600);
    await tester.enterText(codeField.first, riderCode);
    await step(tester, 'rider code typed', 2500);
    await tapText(tester, riderL10n.riderRequestCodeSubmit, what: 'Use code');
    await waitFor(
      tester,
      find.text(riderL10n.riderModeHint),
      what: 'the approved screen',
      timeout: const Duration(seconds: 40),
    );
    say('after the code: ${visibleText(tester)}');
    await step(tester, 'rider approved', 2500);
    await tester.pageBack();
    await hold(tester, 1500);
  } else {
    say('already a rider on this account, skipping the code');
  }

  await waitFor(
    tester,
    find.text(riderL10n.riderModeLabel),
    what: 'the Rider mode row',
    timeout: const Duration(seconds: 40),
  );
  await tapRow(tester, riderL10n.riderModeLabel, what: 'Rider mode');
  for (var i = 0; i < 20 && find.byType(RiderHomeScreen).evaluate().isEmpty; i++) {
    await hold(tester, 500);
  }
  for (var attempt = 1;
      attempt <= 3 && find.byType(RiderHomeScreen).evaluate().isEmpty;
      attempt++) {
    say('attempt $attempt: no rider home; approved=${riderApproved.value}, '
        'screen: ${visibleText(tester)}');
    if (attempt == 1) {
      await tester.tap(find.text(riderL10n.riderModeLabel).hitTestable().last,
          warnIfMissed: true);
      await hold(tester, 1500);
    } else {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await hold(tester, 3000);
      if (attempt == 2) {
        await tapRow(tester, riderL10n.riderModeLabel, what: 'Rider mode again');
      } else {
        await riderSide.choose(RiderSide.rider);
      }
      await hold(tester, 1500);
    }
  }
  await waitFor(tester, find.byType(RiderHomeScreen), what: 'the rider home');
  await step(tester, 'rider home', 4000);

  // ---- on shift ---------------------------------------------------------
  // The presence line reads after the home opens; wait for it before deciding.
  for (var i = 0;
      i < 40 &&
          find.text(riderL10n.riderShiftStart).evaluate().isEmpty &&
          find.text(riderL10n.riderOnline).evaluate().isEmpty &&
          find.text(riderL10n.riderOffline).evaluate().isEmpty;
      i++) {
    await hold(tester, 250);
  }
  if (find.text(riderL10n.riderShiftStart).evaluate().isNotEmpty) {
    await tapText(tester, riderL10n.riderShiftStart, what: 'Start shift');
    await step(tester, 'on shift', 3500);
  } else if (find.text(riderL10n.riderOnline).evaluate().isNotEmpty) {
    say('already online');
    await step(tester, 'already online', 2500);
  } else if (find.text(riderL10n.riderOffline).evaluate().isNotEmpty) {
    await tapText(tester, riderL10n.riderOffline, what: 'the offline pill');
    await step(tester, 'back online', 3500);
  }
  for (var i = 0; i < 4; i++) {
    final cont = find.text(riderL10n.riderLocationSheetContinue);
    if (cont.evaluate().isEmpty) break;
    await tester.tap(cont.last, warnIfMissed: false);
    await hold(tester, 1400);
    say('dismissed the location sheet');
  }

  // The pool reads when the home opens and then on its own 30 s timer. Going
  // online after opening would leave the home on its offline snapshot for
  // half a minute of video, so step over to the customer side and back: the
  // home opens again and reads the online pool at once.
  await tapText(
    tester,
    riderL10n.riderShopAsCustomer,
    what: 'Shop as a customer',
  );
  await waitFor(tester, find.byType(HomeScreen), what: 'the customer side');
  await hold(tester, 1200);
  await tapText(tester, catalog.navProfile, what: 'the Profile tab');
  await hold(tester, 1500);
  // The profile opens at the top on this fresh visit; bring the Account
  // section's row on screen the way the first visit did.
  for (var i = 0;
      i < 4 &&
          find.text(riderL10n.riderModeLabel).hitTestable().evaluate().isEmpty;
      i++) {
    await tester.dragFrom(const Offset(200, 620), const Offset(0, -280));
    await hold(tester, 700);
  }
  await waitFor(
    tester,
    find.text(riderL10n.riderModeLabel),
    what: 'the Rider mode row',
    timeout: const Duration(seconds: 40),
  );
  await tapRow(tester, riderL10n.riderModeLabel, what: 'Rider mode');
  await waitFor(
    tester,
    find.byType(RiderHomeScreen),
    what: 'the rider home again',
  );
  await step(tester, 'rider home again', 2500);
  for (var i = 0; i < 4; i++) {
    final cont = find.text(riderL10n.riderLocationSheetContinue);
    if (cont.evaluate().isEmpty) break;
    await tester.tap(cont.last, warnIfMissed: false);
    await hold(tester, 1400);
    say('dismissed the location sheet again');
  }

  // ---- take the order ---------------------------------------------------
  final claim = find.byWidgetPredicate(
    (w) => w.key?.toString().contains('rider_pool_claim') ?? false,
  );
  await waitFor(tester, claim, what: 'the claim button');
  await tester.ensureVisible(claim.first);
  await hold(tester, 600);
  await tester.tapAt(tester.getCenter(claim.first));
  await step(tester, 'claimed', 3500);

  // The claim moves the order from the pool onto the rider's own list; its
  // card is the way into the order screen.
  final jobCard = find.byWidgetPredicate(
    (w) => w.key?.toString().contains('rider_job_card_') ?? false,
  );
  await waitFor(tester, jobCard, what: 'the claimed job card');
  await tester.ensureVisible(jobCard.first);
  await hold(tester, 800);
  await tester.tapAt(tester.getCenter(jobCard.first));
  await hold(tester, 1500);

  // ---- and deliver it ---------------------------------------------------
  await swipeUp(tester, riderL10n.riderSwipePickedUp);
  await step(tester, 'picked up', 3000);
  await swipeUp(tester, riderL10n.riderSwipeOnTheWay);
  await step(tester, 'on the way', 3000);
  await swipeUp(tester, riderL10n.riderSwipeDelivered);
  await step(tester, 'delivered', 2000);
  if (find.text(riderL10n.riderConfirm).evaluate().isNotEmpty) {
    await tapText(tester, riderL10n.riderConfirm, what: 'Confirm');
  }
  await step(tester, 'done', 9000);

  say('rider finished: ${visibleText(tester)}');
  await mark('rider.done');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // The debug ribbon is drawn by MaterialApp in a debug build, and a Simulator
  // build is always a debug build (flutter only builds debug for the
  // Simulator). This is the same switch `flutter run` flips when it takes a
  // screenshot; set before the app builds its first frame, it keeps the ribbon
  // out of every frame of the video. Nothing in the app is changed.
  WidgetsApp.debugAllowBannerOverride = false;

  // Which run this is, decided from the markers the runner leaves behind (the
  // backend is not up until main() runs, so this cannot be asked of Supabase).
  final warmed = hasMarker('warm.done');
  final customerDone = hasMarker('done');
  final phase = !warmed
      ? 'the warm-up'
      : customerDone
      ? 'the rider half'
      : 'the customer half';
  testWidgets(phase, (tester) async {
    try {
      if (!warmed) {
        await warmUp(tester);
      } else if (customerDone) {
        await riderTake(tester);
      } else {
        await take(tester);
      }
    } on Object catch (e) {
      await mark('fail', '$e');
      rethrow;
    }
  });
}
