import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Values the job passes at build time. The first two are the app's own,
/// because a test is compiled with the same defines `main()` reads.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const vendorEmail = String.fromEnvironment('E2E_VENDOR_EMAIL');
const vendorPassword = String.fromEnvironment('E2E_VENDOR_PASSWORD');
const riderCode = String.fromEnvironment('E2E_RIDER_CODE');
const shopName = String.fromEnvironment('E2E_SHOP_NAME', defaultValue: 'Nour Kitchen');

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
  print('FLOW: $message');
}

Future<void> beat(WidgetTester tester, [int ms = 900]) async {
  await tester.pump(Duration(milliseconds: ms));
}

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
  await beat(tester, 700);
}

/// Taps the first thing that carries [text].
Future<void> tapText(WidgetTester tester, String text, {String? what}) =>
    tapFinder(tester, find.text(text), what: what ?? '"$text"');

/// Taps a row by its label, and says which copy it hit.
///
/// A route the take has moved past stays in the widget tree, so a label can
/// have two matches: one on the screen, one under it. The last copy is the one
/// built most recently, which is the one on top, and its centre is where the
/// finger goes. Tapping the finder instead lets the covering screen swallow it
/// with nothing in the log to say so.
Future<void> tapRow(WidgetTester tester, String label, {String? what}) async {
  final all = find.text(label);
  await waitFor(tester, all, what: what ?? '"$label"');
  final live = all.hitTestable();
  say('"$label": ${all.evaluate().length} in the tree, '
      '${live.evaluate().length} on screen');
  await tester.ensureVisible(all.last);
  await tester.pump(const Duration(milliseconds: 300));
  final target = live.evaluate().isNotEmpty ? live.last : all.last;
  final centre = tester.getCenter(target);
  say('tapping "$label" at $centre');
  await tester.tapAt(centre);
  await beat(tester, 900);
}

/// Signs in over the auth API and returns the access token. The kitchen leg is
/// not on screen: it accepts and readies the order the way its dashboard would,
/// so the video needs no browser.
Future<String> passwordSignIn(String email, String password) async {
  final res = await http.post(
    Uri.parse('$supabaseUrl/auth/v1/token?grant_type=password'),
    headers: {'apikey': supabaseKey, 'Content-Type': 'application/json'},
    body: jsonEncode({'email': email, 'password': password}),
  );
  if (res.statusCode >= 300) {
    fail('password sign-in for $email failed ${res.statusCode}: ${res.body}');
  }
  return (jsonDecode(res.body) as Map<String, dynamic>)['access_token'] as String;
}

Future<dynamic> rpc(String name, Map<String, dynamic> params, String token) async {
  final res = await http.post(
    Uri.parse('$supabaseUrl/rest/v1/rpc/$name'),
    headers: {
      'apikey': supabaseKey,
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
  final res = await http.get(
    Uri.parse(
      '$supabaseUrl/rest/v1/orders?select=id,order_parts(id)&order=placed_at.desc&limit=1',
    ),
    headers: {'apikey': supabaseKey, 'Authorization': 'Bearer $token'},
  );
  if (res.statusCode >= 300) fail('reading the order failed ${res.statusCode}: ${res.body}');
  final rows = jsonDecode(res.body) as List<dynamic>;
  if (rows.isEmpty) fail('no order was placed');
  final parts = (rows.first as Map<String, dynamic>)['order_parts'] as List<dynamic>;
  return parts.map((p) => (p as Map<String, dynamic>)['id'] as String).toList();
}

/// The kitchen accepts the order and marks it ready, part by part.
Future<void> kitchenAccepts(List<String> partIds) async {
  final token = await passwordSignIn(vendorEmail, vendorPassword);
  for (final id in partIds) {
    await rpc('vendor_order_action', {'p_part_id': id, 'p_action': 'accept'}, token);
    await rpc('vendor_order_action', {'p_part_id': id, 'p_action': 'ready'}, token);
  }
  say('kitchen accepted and readied ${partIds.length} part(s)');
}
