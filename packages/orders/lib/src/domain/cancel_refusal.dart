/// Why the server refused a cancel, in the small set of answers the screen can
/// act on.
///
/// Mapped at the boundary from the server's code and never passed through as
/// text: a server message rendered raw is its own class of problem, and the row
/// only needs to know which of these happened.
enum CancelRefusal {
  /// The shop has taken the order (`cancel_order:vendor_accepted`). The row
  /// closes and says so: the customer's own tap has just told us.
  shopAccepted,

  /// A rider is carrying the food (`cancel_order:past_pickup`). Closed, with the
  /// sentence that names the bag rather than the shop.
  withRider,

  /// Everything else - a network drop, a timeout, an answer we do not
  /// recognise. The button stays and the row asks them to try again, because for
  /// these trying again is the answer.
  retry;

  /// True when this answer is the end of it: the row closes on the reason and
  /// stops offering the button. A retryable failure is not one of these - the
  /// customer keeps their control and only the inline line changes.
  bool get closes => this == shopAccepted || this == withRider;
}

/// Thrown when the server refuses a cancel, carrying which refusal it was.
///
/// Distinct from OrderFailure, which is about placing: the two are answered
/// differently on the screen, and flattening them into one exception is what
/// made a taken order say "try again".
class CancelRefused implements Exception {
  const CancelRefused(this.refusal);

  final CancelRefusal refusal;
}
