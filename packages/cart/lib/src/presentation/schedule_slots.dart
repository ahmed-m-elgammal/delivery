/// The times a customer may choose for a scheduled order (0345).
///
/// The server owns the rule - a slot at least `scheduled_min_lead_min` ahead,
/// inside the shop's hours - and refuses anything else. This is the list the
/// picker offers so the customer is not walked into a refusal: half-hour steps
/// from the floor to the end of the window, never a time already past.
///
/// Kept pure so it is testable without a widget: give it a clock and it answers
/// the same list every time.
library;

/// Half-hour slots from [now] plus [floor], up to [within] later.
///
/// The first slot is rounded up to the next half hour: a slot at 18:07 is not a
/// time any kitchen quotes. [step] is 30 minutes by default.
List<DateTime> scheduleSlots({
  required DateTime now,
  Duration floor = const Duration(minutes: 30),
  Duration within = const Duration(hours: 6),
  Duration step = const Duration(minutes: 30),
}) {
  final earliest = now.add(floor);
  // round up to the next step boundary from midnight, so the slots land on the
  // half hour and the hour whatever time it is now
  final midnight = DateTime(earliest.year, earliest.month, earliest.day);
  final sinceMidnight = earliest.difference(midnight);
  final steps = (sinceMidnight.inSeconds / step.inSeconds).ceil();
  var slot = midnight.add(step * steps);
  final last = now.add(within);
  final slots = <DateTime>[];
  while (!slot.isAfter(last)) {
    slots.add(slot);
    slot = slot.add(step);
  }
  return slots;
}
