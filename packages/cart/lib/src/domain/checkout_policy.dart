/// What the backend's checkout policy says, in numbers the screen can print.
///
/// Every value here is a dashboard setting, never a constant in the app
/// (AGENTS.md rule 5). A build that could not read the settings hands over
/// [unknown], and the screen then prints no promise at all rather than one the
/// server would not keep.
class CheckoutPolicy {
  const CheckoutPolicy({this.cancelWindowMinutes});

  /// Nothing read: the screen says nothing about cancelling.
  static const CheckoutPolicy unknown = CheckoutPolicy();

  /// The dashboard setting `cancel_window_min`: how long a customer may cancel
  /// for free, snapshotted into the order at placement (0035). Null when the
  /// build could not read it.
  final int? cancelWindowMinutes;
}
