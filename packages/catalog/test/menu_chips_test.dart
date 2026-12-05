import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/menu_chip_pill.dart';
import 'package:catalog/src/presentation/widgets/menu_section_chips.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

const _sections = [
  MenuSection(id: 'grills', nameEn: 'Grills', nameAr: 'مشاوي'),
  MenuSection(id: 'drinks', nameEn: 'Drinks', nameAr: 'مشروبات'),
];

Widget _host({
  String? selected,
  ValueChanged<String?>? onSelect,
  Locale locale = const Locale('en'),
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: MenuSectionChips(
        sections: _sections,
        selectedId: selected,
        onSelect: onSelect ?? (_) {},
      ),
    ),
  ),
);

/// A host that owns the selection, the way the vendor screen does.
class _SelectingHost extends StatefulWidget {
  const _SelectingHost();

  @override
  State<_SelectingHost> createState() => _SelectingHostState();
}

class _SelectingHostState extends State<_SelectingHost> {
  String? _selected;

  @override
  Widget build(BuildContext context) => _host(
    selected: _selected,
    onSelect: (id) => setState(() => _selected = id),
  );
}

/// The pill's own rectangle on screen.
Rect _pillRect(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.byType(MenuChipPill),
        matching: find.byType(DecoratedBox),
      )
      .first,
);

/// The rectangle of the chip carrying [label].
Rect _chipRect(WidgetTester tester, String label) => tester.getRect(
  find.ancestor(of: find.text(label), matching: find.byType(AppChip)),
);

void main() {
  testWidgets('the pill sits on the selected chip (English)', (tester) async {
    await tester.pumpWidget(_host(selected: 'drinks'));
    await tester.pumpAndSettle();
    expect(_pillRect(tester), _chipRect(tester, 'Drinks'));
  });

  testWidgets('the pill sits on the selected chip (Arabic, RTL)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        selected: 'grills',
        locale: const Locale('ar'),
        direction: TextDirection.rtl,
      ),
    );
    await tester.pumpAndSettle();
    // the chips are mirrored by the layout; the pill follows the chip
    expect(_pillRect(tester), _chipRect(tester, 'مشاوي'));
  });

  testWidgets('selecting another chip slides the pill onto it', (tester) async {
    await tester.pumpWidget(const _SelectingHost());
    await tester.pumpAndSettle();
    expect(_pillRect(tester), _chipRect(tester, 'All'));

    await tester.tap(find.text('Grills'));
    await tester.pumpAndSettle();
    expect(_pillRect(tester), _chipRect(tester, 'Grills'));

    await tester.tap(find.text('Drinks'));
    await tester.pumpAndSettle();
    expect(_pillRect(tester), _chipRect(tester, 'Drinks'));
  });

  testWidgets('the selection callback reports null for All', (tester) async {
    final picked = <String?>[];
    await tester.pumpWidget(_host(selected: 'grills', onSelect: picked.add));
    await tester.pumpAndSettle();

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(picked, [null]);
  });
}
