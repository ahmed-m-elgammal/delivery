/// The phone's order notifications, as the rider's profile switch sees them.
///
/// The composition root wires this to the same setting the customer's switch
/// writes, so a rider has one answer on this phone and not two. The seam is
/// here, not in the widget, because the module must not reach into settings.
abstract class RiderNotifications {
  /// Whether the phone allows them now, never what was once asked for.
  Future<bool> enabled();

  /// Asks the phone when it can still be asked, or turns them off, and answers
  /// with what the phone allows now. A refusal answers false.
  Future<bool> setEnabled({required bool enabled});

  /// True when the phone has refused for good, or they were switched off in
  /// system settings: the switch cannot turn them on from here, so the row says
  /// where to allow them instead of looking like a preference never set.
  Future<bool> blocked();
}
