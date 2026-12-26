/// What the backend's checkout policy says, in numbers the screen can print.
///
/// Every value here is a dashboard setting, never a constant in the app
/// (AGENTS.md rule 5). A build that could not read the settings hands over
/// [unknown], and the screen then prints no promise at all rather than one the
/// server would not keep.
class CheckoutPolicy {
  const CheckoutPolicy({
    this.cancelWindowMinutes,
    this.scheduledFreeCancelMinutes,
  });

  /// Nothing read: the screen says nothing about cancelling.
  static const CheckoutPolicy unknown = CheckoutPolicy();

  /// The dashboard setting `cancel_window_min`: how long a customer may cancel
  /// for free, snapshotted into the order at placement (0035). Null when the
  /// build could not read it.
  final int? cancelWindowMinutes;

  /// The dashboard setting `scheduled_free_cancel_before_min`: how long before
  /// a chosen time a customer may still cancel for free (0352, 0360). Null when
  /// the build could not read it, and the cart then promises nothing about a
  /// scheduled order rather than the five-minute window it would not keep.
  final int? scheduledFreeCancelMinutes;

  /// What the cart may promise about cancelling this bag: the scheduled window
  /// when the customer chose a time, the plain window otherwise. Null when the
  /// setting it needs was not read.
  CancelPromise? promise({required bool scheduled}) {
    if (!scheduled) {
      final plain = cancelWindowMinutes;
      return plain == null ? null : CancelPromise(plain, scheduled: false);
    }
    final forSlot = scheduledFreeCancelMinutes;
    return forSlot == null ? null : CancelPromise(forSlot, scheduled: true);
  }
}

/// A free-cancel promise the cart can print: the number and which promise it is.
class CancelPromise {
  const CancelPromise(this.minutes, {required this.scheduled});

  final int minutes;

  /// True for an order placed for a later time, whose window counts back from
  /// the chosen time rather than forward from the tap.
  final bool scheduled;
}
