/// What the composition root knows about the customer's newest past order,
/// for the Order history subtitle.
///
/// The screen does not read orders itself (module rule 1): the composition
/// root hands this down, and the two null cases mean different things.
class LastOrderInfo {
  const LastOrderInfo(this.placedOn);

  /// The customer has never ordered.
  const LastOrderInfo.none() : placedOn = null;

  /// When the newest past order was placed; null when there is none.
  final DateTime? placedOn;
}
