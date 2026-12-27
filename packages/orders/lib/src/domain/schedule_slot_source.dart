/// Who answers which times a bag can be scheduled for (0354).
///
/// The server owns the rule: the floor (scheduled_min_lead_min), the same day in
/// Africa/Cairo, nothing after midnight, the shop's own hours and how many
/// orders a mom already has. The app asks and draws the answer, and keeps no
/// copy of any of it, so the picker cannot offer a time place_order refuses.
abstract interface class ScheduleSlotSource {
  /// The times this bag can be ordered for, earliest first.
  Future<List<DateTime>> scheduleSlots(List<String> vendorIds);
}
