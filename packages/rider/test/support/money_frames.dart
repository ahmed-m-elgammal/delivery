import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_orders.dart';

/// A case in the frames file: one screen, one locale, one text scale.
typedef FrameCase = Future<void> Function(WidgetTester, Locale, double);

/// Builds an order screen from a card payload, as the frames file does.
typedef FrameOrder = Future<void> Function(
  WidgetTester t,
  Locale l,
  double s,
  Map<String, dynamic> c,
);

/// The money states 0101's rider_card_json can send, on the screen a rider
/// reads at the door. They live here rather than in the frames file so that
/// file stays under the line cap; they take the frames file's own frameOrder,
/// so a state is still one line and the fixture is the only thing that differs.
///
/// Three states, and no discounted one: 0101 computes the headline as the two
/// printed lines added (or as the cash alone once the fee is ledgered, or NULL
/// while another part could be delivered first), so a total that disagrees with
/// the lines has no server path.
Map<String, FrameCase> moneyCases(FrameOrder frameOrder) => {
  // The fee already ledgered: the part's cash, and the note says so.
  'cash_fee_collected': (t, l, s) async =>
      frameOrder(t, l, s, cardFeeLedgered()),
  // A real zero, printed as a figure rather than as the fee-open copy.
  'cash_zero': (t, l, s) async => frameOrder(t, l, s, cardZero()),
  // NULL while another part could still be delivered first: no figure, and the
  // fee line says where the fee goes.
  'cash_fee_open': (t, l, s) async =>
      frameOrder(t, l, s, cardOtherPartInFlight()),
  // The money card one scroll down, where the note under the fee sits below the
  // fold at the larger text: an unscrolled frame cannot show whether the scroll
  // content carries room for the pinned bar. Arabic at 1.3, where it overflows.
  'cash_note_scrolled': (t, l, s) async {
    await frameOrder(t, l, s, cardOnlyPartLeft());
    // To the end of the list: the drag clamps there, so the frame does not
    // depend on how far a finger happened to move.
    await t.drag(find.byType(ListView), const Offset(0, -600));
    await t.pumpAndSettle();
  },
};
