import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

Widget _scene(Widget child, TextDirection direction) => MaterialApp(
  theme: brandTestTheme(),
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(width: 360, child: child),
      ),
    ),
  ),
);

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('directions is filled, call is the icon beside it', (t) async {
    var routes = 0;
    var calls = 0;
    await t.pumpWidget(
      _scene(
        AppMapActions(
          directionsLabel: 'Directions',
          callLabel: 'Call customer',
          onDirections: () => routes++,
          onCall: () => calls++,
        ),
        TextDirection.ltr,
      ),
    );
    expect(find.text('Directions'), findsOneWidget);
    expect(find.text('Call customer'), findsNothing);
    await t.tap(find.text('Directions'));
    await t.tap(find.byTooltip('Call customer'));
    expect(routes, 1);
    expect(calls, 1);
  });

  testWidgets('no pin searches the address, and each side can stand alone', (
    t,
  ) async {
    await t.pumpWidget(
      _scene(
        AppMapActions(
          directionsLabel: 'Find address',
          callLabel: 'Call customer',
          pinned: false,
          onDirections: () {},
        ),
        TextDirection.ltr,
      ),
    );
    expect(find.text('Find address'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(find.byTooltip('Call customer'), findsNothing);
    await t.pumpWidget(
      _scene(
        AppMapActions(
          directionsLabel: 'Directions',
          callLabel: 'Call branch',
          onCall: () {},
        ),
        TextDirection.ltr,
      ),
    );
    // the call alone keeps its word instead of a bare square
    expect(find.text('Call branch'), findsOneWidget);
    await t.pumpWidget(
      _scene(
        const AppMapActions(directionsLabel: 'Directions', callLabel: 'Call'),
        TextDirection.ltr,
      ),
    );
    expect(find.text('Directions'), findsNothing);
  });

  testWidgets('WhatsApp is a second square beside the call', (t) async {
    var calls = 0;
    var chats = 0;
    await t.pumpWidget(
      _scene(
        AppMapActions(
          directionsLabel: 'Directions',
          callLabel: 'Call customer',
          whatsAppLabel: 'WhatsApp',
          onDirections: () {},
          onCall: () => calls++,
          onWhatsApp: () => chats++,
        ),
        TextDirection.ltr,
      ),
    );
    expect(find.text('Directions'), findsOneWidget);
    // two icons, one name each: neither square is the only thing naming it
    expect(find.byTooltip('Call customer'), findsOneWidget);
    expect(find.byTooltip('WhatsApp'), findsOneWidget);
    await t.tap(find.byTooltip('Call customer'));
    await t.tap(find.byTooltip('WhatsApp'));
    expect(calls, 1);
    expect(chats, 1);
    // no number, no button: the same rule the call side already follows
    await t.pumpWidget(
      _scene(
        AppMapActions(
          directionsLabel: 'Directions',
          callLabel: 'Call customer',
          whatsAppLabel: 'WhatsApp',
          onDirections: () {},
          onCall: () {},
        ),
        TextDirection.ltr,
      ),
    );
    expect(find.byTooltip('WhatsApp'), findsNothing);
  });

  testWidgets('a route with no contacts is the route alone, with no gap', (
    t,
  ) async {
    // A stop with no number: the empty squares list must not leave a gap and
    // an empty row under the filled button.
    await t.pumpWidget(
      _scene(
        AppMapActions(
          directionsLabel: 'Directions',
          callLabel: 'Call customer',
          whatsAppLabel: 'WhatsApp',
          onDirections: () {},
        ),
        TextDirection.ltr,
      ),
    );
    expect(find.text('Directions'), findsOneWidget);
    final heights = t
        .widgetList<SizedBox>(find.byType(SizedBox))
        .map((s) => s.height)
        .where((h) => h != null)
        .toList();
    // one row of the primary-action height and nothing else
    expect(heights.where((h) => h == AppSize.primaryAction).length, 1);
  });

  testWidgets('with no route, each action keeps its word', (t) async {
    await t.pumpWidget(
      _scene(
        AppMapActions(
          directionsLabel: 'Directions',
          callLabel: 'Call customer',
          whatsAppLabel: 'WhatsApp',
          onCall: () {},
          onWhatsApp: () {},
        ),
        TextDirection.ltr,
      ),
    );
    expect(find.text('Call customer'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.byTooltip('WhatsApp'), findsNothing);
  });

  testWidgets('goldens', (t) async {
    for (final lang in {
      'en': TextDirection.ltr,
      'ar': TextDirection.rtl,
    }.entries) {
      final ar = lang.key == 'ar';
      await t.pumpWidget(
        _scene(
          AppMapActions(
            directionsLabel: ar ? 'الاتجاهات' : 'Directions',
            callLabel: ar ? 'كلّم العميل' : 'Call customer',
            onDirections: () {},
            onCall: () {},
          ),
          lang.value,
        ),
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/app_map_actions_${lang.key}.png'),
      );
    }
  });
}
