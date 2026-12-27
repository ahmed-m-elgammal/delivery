import 'package:material_ui/material_ui.dart';

import 'schedule_choice.dart';
import '../checkout_schedule.dart';

/// When the order should arrive (0352): now, or a time the server offers for
/// this bag (0354).
///
/// Its own section, beside the sheet it opens, so the checkout is a list of the
/// things a customer decides rather than one long build method - and so the row
/// that a merge erased once has a home of its own, where a merge has to look at
/// it. The screen feeds it the schedule and one callback and nothing else.
class CartScheduleSection extends StatelessWidget {
  const CartScheduleSection({
    required this.schedule,
    required this.onOpen,
    super.key,
  });

  /// The chosen time, and the times on offer for this bag.
  final CheckoutSchedule schedule;

  /// Asks the server for the times, when the row is opened.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) =>
      ScheduleChoice(schedule: schedule, onOpen: onOpen);
}
