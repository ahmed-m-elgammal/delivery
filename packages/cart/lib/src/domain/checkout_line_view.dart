/// One line of the order summary, ready to draw: the customer's own line, the
/// server's price for it, and the words for it in the language on screen.
///
/// The view model builds these, so no widget decides which number to trust or
/// which language to read (AGENTS.md rule 1).
class CheckoutLineView {
  const CheckoutLineView({
    required this.vendorId,
    required this.lineKey,
    required this.name,
    required this.quantity,
    this.variantLabel,
    this.options = const [],
    this.lineTotalPiasters,
  });

  /// The vendor whose part holds the line; the stepper reports it back.
  final String vendorId;

  /// The cart's own key for the line, which is what a quantity change names.
  final String lineKey;

  /// The item's name in the language on screen.
  final String name;

  /// The size or variant, when the item has one.
  final String? variantLabel;

  /// The choices made for this line, in the language on screen.
  final List<String> options;

  final int quantity;

  /// What the server charged for the line; null before a quote answers, and the
  /// row then draws no amount instead of an invented one.
  final int? lineTotalPiasters;
}
