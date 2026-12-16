import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_orders.dart';
import 'money_frames.dart' show FrameCase, FrameOrder;

/// The refusal control, in the one state it is for.
///
/// It lives here rather than in the frames file for the same reason the money
/// cases do: that file is held to the 350-line cap. It takes the frames file's
/// own frameOrder, so a state stays one line and the fixture is the only thing
/// that differs.
Map<String, FrameCase> refusalCases(FrameOrder frameOrder) => {
  // The rider has the food and is at the door, and nothing has gone wrong yet:
  // the control is drawn under the items card, where rider_order_screen.dart
  // puts it. Scrolled to the end so the control is on screen at all, and in
  // both languages, because a label that wraps in Arabic and not in English is
  // the kind of thing only the Arabic frame shows.
  //
  // The counterpart matters as much: order_cancelled_underneath in the frames
  // file is the same control where it must not be drawn, a bag cancelled
  // underneath the rider. A control with a frame only in its broken state is a
  // control nobody looked at.
  'order_refuse_action': (t, l, s) async {
    await frameOrder(t, l, s, card(status: 'picked_up'));
    // To the end of the list: the drag clamps there, so the frame does not
    // depend on how far a finger happened to move.
    await t.drag(find.byType(ListView), const Offset(0, -600));
    await t.pumpAndSettle();
  },
};
