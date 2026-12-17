import 'dart:ui';

import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every pin wants its name, and the map cannot show two names on top of each
/// other or a name on top of a pin. These tests pin the rule that decides:
/// where a name goes, who yields, and that the same shops keep the same names.
void main() {
  const below = Rect.fromLTWH(0, 0, 100, 18);

  /// A claim whose four candidate slots are laid out from [left]/[top] the way
  /// the map lays them out: below, above, right, left.
  PinLabelClaim claim(
    String id, {
    required Rect at,
    bool open = true,
    bool selected = false,
    int order = 0,
  }) => PinLabelClaim(
    id: id,
    slots: [
      at,
      Rect.fromLTWH(at.left, at.top - 40, at.width, at.height),
      Rect.fromLTWH(at.right + 4, at.top, at.width, at.height),
      Rect.fromLTWH(at.left - 4 - at.width, at.top, at.width, at.height),
    ],
    open: open,
    selected: selected,
    order: order,
  );

  test('names that cannot cross each other all draw', () {
    final plan = planPinLabels([
      claim('a', at: below),
      claim('b', at: below.translate(120, 0)),
      claim('c', at: below.translate(240, 0)),
    ]);
    expect(plan, {'a': 0, 'b': 0, 'c': 0});
  });

  test('two names in the same place: one draws where it wanted, one moves', () {
    final plan = planPinLabels([
      claim('a', at: below),
      claim('b', at: below),
    ]);
    expect(plan['a'], 0, reason: 'first in order keeps its preferred place');
    expect(plan['b'], isNotNull);
    expect(plan['b'], isNot(0), reason: 'it had to move to fit');
  });

  test('a name moves rather than disappearing when below is taken', () {
    final plan = planPinLabels([
      claim('a', at: below),
      claim('b', at: below, order: 1),
    ]);
    expect(plan.keys, containsAll(['a', 'b']));
    expect(plan['b'], 1, reason: 'above is the second choice');
  });

  test('a name blocked on three sides takes the fourth rather than dropping', () {
    // the rule is "move, then drop": only a name with nowhere at all is lost
    final plan = planPinLabels([
      claim('blocker', at: Rect.fromLTWH(0, 0, 400, 400), selected: true),
      claim('crowded', at: below, order: 1),
    ]);
    expect(plan['blocker'], 0);
    expect(plan['crowded'], 1, reason: 'above the blocker was the first free side');
  });

  test('the open shop keeps its place and the closed one moves', () {
    final plan = planPinLabels([
      claim('closed', at: below, open: false, order: 0),
      claim('open', at: below, order: 1),
    ]);
    expect(plan['open'], 0);
    expect(plan['closed'], isNot(0));
  });

  test('the chosen pin picks first, so the map and the card agree', () {
    final plan = planPinLabels([
      claim('other', at: below, order: 0),
      claim('chosen', at: below, selected: true, order: 1),
    ]);
    expect(plan['chosen'], 0);
    expect(plan['other'], isNot(0));
  });

  test('a closed shop yields its place but keeps its name', () {
    final plan = planPinLabels([
      claim('open', at: below, selected: true),
      claim('closed', at: below, open: false, order: 1),
    ]);
    expect(plan['open'], 0);
    expect(plan['closed'], isNotNull, reason: 'it moves rather than vanishes');
    expect(plan['closed'], isNot(0));
  });

  test('the same pins keep the same names on the next rebuild', () {
    final claims = [
      claim('a', at: below),
      claim('b', at: below, open: false, order: 1),
      claim('c', at: below.translate(120, 0), order: 2),
    ];
    expect(planPinLabels(claims), planPinLabels(claims));
  });

  test('no pins, no names', () {
    expect(planPinLabels(const []), isEmpty);
  });

  group('a dot is claimed before any name', () {
    Rect dot(double left, double top) => Rect.fromLTWH(left, top, 20, 20);

    test('a name that would cover another pin takes its next slot', () {
      final plan = planPinLabels(
        [claim('wide', at: Rect.fromLTWH(0, 100, 220, 18))],
        reserved: [dot(200, 100)],
      );
      expect(plan['wide'], isNotNull);
      expect(plan['wide'], isNot(0), reason: 'below was over the dot');
    });

    test('a name with every slot over a dot drops', () {
      final plan = planPinLabels(
        [claim('wide', at: Rect.fromLTWH(0, 100, 220, 18))],
        reserved: [
          for (var y = 40; y <= 160; y += 20)
            for (var x = -260; x <= 260; x += 20) dot(x.toDouble(), y.toDouble()),
        ],
      );
      expect(plan, isEmpty);
    });
  });
}
