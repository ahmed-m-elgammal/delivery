import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The three shared controls that carry a name but had no button role.
///
/// Each is a control a customer taps, and each one already told a screen reader
/// what it was: the card's own words, the icon button's tooltip, the sheet
/// option's label. None of them said it could be pressed, so a reader heard a
/// name and no way to act on it. These assertions read the node the platform
/// receives, not the widget's intent, because that is what the difference was:
/// a role written around a Card lands on an empty node beside the words, so
/// only a flag on the named node counts here.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: Center(child: child)),
      ),
    );
    await tester.pump();
  }

  bool flag(Object? value) =>
      value is bool ? value : value == Tristate.isTrue;

  /// The button flag on the node that carries [finder]'s words.
  bool isButton(WidgetTester tester, Finder finder) {
    final node = tester.getSemantics(finder).getSemanticsData();
    return flag(node.flagsCollection.isButton);
  }

  testWidgets('a tappable card is a button, and keeps its words', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      AppCard(onTap: () {}, child: const Text('Abu Tarek Restaurant')),
    );
    final words = find.text('Abu Tarek Restaurant');
    expect(isButton(tester, words), isTrue);
    expect(
      tester.getSemantics(words).getSemanticsData().hasAction(
        SemanticsAction.tap,
      ),
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('a card with no tap is not a button', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const AppCard(child: Text('Delivery fee')));
    expect(isButton(tester, find.text('Delivery fee')), isFalse);
    handle.dispose();
  });

  testWidgets('a named icon button is a button', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      AppIconButton(
        icon: Icons.shopping_cart_rounded,
        label: 'View cart',
        onTap: () {},
      ),
    );
    // the name an icon button carries is its tooltip, so the role has to land
    // on the same node as that tooltip and the tap
    final data = tester.getSemantics(find.byType(InkWell)).getSemanticsData();
    expect(flag(data.flagsCollection.isButton), isTrue);
    expect(data.tooltip, 'View cart');
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    handle.dispose();
  });

  testWidgets('an option with no tap is not a button', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      const AppSheetOption(
        icon: Icons.location_on_rounded,
        label: 'Deliver to this address',
      ),
    );
    expect(isButton(tester, find.text('Deliver to this address')), isFalse);
    handle.dispose();
  });

  testWidgets('a sheet option is a button, and keeps its word', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      AppSheetOption(
        icon: Icons.location_on_rounded,
        label: 'Deliver to this address',
        onTap: () {},
      ),
    );
    final words = find.text('Deliver to this address');
    expect(isButton(tester, words), isTrue);
    handle.dispose();
  });
}
