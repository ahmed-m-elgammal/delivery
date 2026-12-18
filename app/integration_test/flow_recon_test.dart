// A walk that never gives up at a wall: at every step it writes what is on
// screen and what widgets are there, then tries the next plausible move. One
// run of this is worth several runs of the real take, because the log comes back
// with every screen's vocabulary instead of the first one it could not find.
import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/features/profile/profile_wiring.dart' show appLocale;
import 'package:mobile/main.dart' as app;
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/flow_harness.dart';

const _locale = String.fromEnvironment('FLOW_LOCALE', defaultValue: 'en');

/// Every widget type and every visible string, deduped. This is the thing the
/// next edit of the take is written from.
String vocabulary(WidgetTester tester) {
  final out = <String>{};
  for (final w in tester.allWidgets) {
    final name = w.runtimeType.toString();
    if (w is Text) {
      final text = w.data ?? w.textSpan?.toPlainText();
      if (text != null && text.trim().isNotEmpty) out.add('Text(${text.trim()})');
      continue;
    }
    if (RegExp(r'Button|Card|Tile|Field|Swipe|Sheet|Bar|Row|List|Tab|Nav|Switch|Check|Chip|Stepper|Image')
        .hasMatch(name)) {
      out.add(name);
    }
  }
  final list = out.toList()..sort();
  return list.join(' | ');
}

Future<bool> step(WidgetTester tester, String name, Future<void> Function() action) async {
  say('STEP $name');
  try {
    await action();
    await tester.pump(const Duration(milliseconds: 900));
    say('OK $name; screen: ${visibleText(tester)}');
    say('VOCAB $name: ${vocabulary(tester)}');
    return true;
  } catch (e) {
    say('WALL $name: $e');
    say('WALL screen: ${visibleText(tester)}');
    say('WALL vocab: ${vocabulary(tester)}');
    return false;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('recon walk', (tester) async {
    app.main();
    if (_locale == 'ar') appLocale.value = const Locale('ar');

    final home = find.byType(HomeScreen);
    for (var i = 0; i < 480; i++) {
      if (home.evaluate().isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 250));
    }
    if (home.evaluate().isEmpty) {
      say('WALL no home: ${visibleText(tester)}');
      say('WALL vocab: ${vocabulary(tester)}');
      return;
    }
    say('OK home; screen: ${visibleText(tester)}');
    say('VOCAB home: ${vocabulary(tester)}');

    final context = tester.element(home);
    final catalog = CatalogLocalizations.of(context);
    final cartL10n = CartLocalizations.of(context);
    final riderL10n = RiderLocalizations.of(context);

    await step(tester, 'close the offer', () async {
      if (find.text(catalog.offerClose).evaluate().isEmpty) return;
      await tester.tap(find.text(catalog.offerClose).first);
    });

    // The shop card is the one thing that has not opened yet. Try every way of
    // hitting it and say which one works, instead of guessing once per run.
    final strategies = <String, Future<void> Function()>{
      'tap the text': () async {
        await tester.tap(find.text(shopName).first, warnIfMissed: false);
      },
      'tap the VendorCard ancestor': () async {
        final card = find.ancestor(
          of: find.text(shopName).first,
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == 'VendorCard',
          ),
        );
        if (card.evaluate().isEmpty) throw StateError('no VendorCard ancestor');
        await tester.tap(card.first, warnIfMissed: false);
      },
      'tap the InkWell ancestor': () async {
        final ink = find.ancestor(
          of: find.text(shopName).first,
          matching: find.byType(InkWell),
        );
        if (ink.evaluate().isEmpty) throw StateError('no InkWell ancestor');
        await tester.tap(ink.first, warnIfMissed: false);
      },
      'tap the centre of the card rect': () async {
        final card = find.ancestor(
          of: find.text(shopName).first,
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == 'VendorCard',
          ),
        );
        final target = card.evaluate().isNotEmpty ? card.first : find.text(shopName).first;
        await tester.ensureVisible(target);
        await tester.pump(const Duration(milliseconds: 600));
        final rect = tester.getRect(target);
        say('card rect: $rect');
        await tester.tapAt(rect.center);
      },
    };

    for (final entry in strategies.entries) {
      final opened = await step(tester, 'open the shop: ${entry.key}', () async {
        await entry.value();
        await tester.pump(const Duration(seconds: 3));
        if (find.byType(VendorScreen).evaluate().isEmpty) {
          throw StateError('still not on the menu');
        }
      });
      if (opened) break;
      // a tap that opened something else has to be undone before the next try
      if (find.byType(VendorScreen).evaluate().isEmpty) {
        say('after ${entry.key}: ${visibleText(tester)}');
      }
    }

    await step(tester, 'add an item', () async {
      final add = find.byKey(const ValueKey('add'));
      if (add.evaluate().isEmpty) throw StateError('no add key');
      await tester.tap(add.first);
      await tester.pump(const Duration(seconds: 1));
    });

    await step(tester, 'open the basket', () async {
      await tester.tap(find.byType(AppCartButton).first);
      await tester.pump(const Duration(seconds: 2));
    });

    await step(tester, 'place the order', () async {
      final place = find.textContaining(cartL10n.placeOrderPlain);
      if (place.evaluate().isEmpty) throw StateError('no place order button');
      await tester.tap(place.first);
      await tester.pump(const Duration(seconds: 4));
    });

    await step(tester, 'read the order', () async {
      final token = Supabase.instance.client.auth.currentSession!.accessToken;
      final parts = await latestOrderParts(token);
      say('order parts: ${parts.length}');
      await kitchenAccepts(parts);
    });

    await step(tester, 'profile tab', () async {
      await tester.tap(find.text(catalog.navProfile).first);
      await tester.pump(const Duration(seconds: 2));
    });

    await step(tester, 'rider row', () async {
      await tester.tap(find.text(riderL10n.riderRequestRowTitle).first);
      await tester.pump(const Duration(seconds: 2));
    });

    await step(tester, 'enter the code', () async {
      final field = find.byType(TextField);
      if (field.evaluate().isEmpty) throw StateError('no text field');
      await tester.enterText(field.first, riderCode);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(riderL10n.riderRequestCodeSubmit).first);
      await tester.pump(const Duration(seconds: 3));
    });

    say('DONE recon');
  });
}
