import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';

RiderOrder _card(String partId) =>
    RiderOrder.fromJson({'part_id': partId, 'number': 'MK-1', 'status': 'ready'});

/// The push names a bag; the home opens that card as soon as it has it, once.
void main() {
  Widget tree(
    ValueNotifier<String?> part,
    RiderOrder? Function(String) orderFor,
    void Function(RiderOrder) onOpen,
  ) => MaterialApp(
    home: RiderPushFocus(
      partId: part,
      orderFor: orderFor,
      onOpen: onOpen,
      child: const Text('home'),
    ),
  );

  testWidgets('the card opens once the list has it, and only once', (
    tester,
  ) async {
    final part = ValueNotifier<String?>(null);
    final opened = <String>[];
    RiderOrder? loaded;

    await tester.pumpWidget(
      tree(part, (id) => loaded?.partId == id ? loaded : null, (o) => opened.add(o.partId)),
    );
    part.value = 'part-1';
    await tester.pump();
    expect(opened, isEmpty, reason: 'the list has not loaded that bag yet');

    loaded = _card('part-1');
    await tester.pumpWidget(
      tree(part, (id) => loaded?.partId == id ? loaded : null, (o) => opened.add(o.partId)),
    );
    await tester.pump();
    expect(opened, ['part-1']);
    expect(part.value, isNull, reason: 'the notifier is cleared as it opens');

    await tester.pumpWidget(
      tree(part, (id) => loaded?.partId == id ? loaded : null, (o) => opened.add(o.partId)),
    );
    await tester.pump();
    expect(opened, ['part-1'], reason: 'a rebuild does not open it twice');
  });

  testWidgets('a bag the list does not have opens nothing', (tester) async {
    final part = ValueNotifier<String?>('part-9');
    final opened = <String>[];
    await tester.pumpWidget(tree(part, (_) => null, (o) => opened.add(o.partId)));
    await tester.pump();
    await tester.pump();
    expect(opened, isEmpty);
    expect(part.value, 'part-9', reason: 'the push is not thrown away');
  });

  testWidgets('no push, no opening', (tester) async {
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: RiderPushFocus(
          partId: null,
          orderFor: (id) => _card(id),
          onOpen: (o) => opened.add(o.partId),
          child: const Text('home'),
        ),
      ),
    );
    await tester.pump();
    expect(opened, isEmpty);
  });
}
