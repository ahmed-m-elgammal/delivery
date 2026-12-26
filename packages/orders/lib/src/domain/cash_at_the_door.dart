/// Cash at the door: the money the customer hands the rider, and the change
/// that comes back.
///
/// Cash on delivery is the only method v1 takes (AGENTS.md rule 6), and the
/// order's own total is the only number involved: every option here is that
/// total rounded up to a step a hand of cash is counted in, so the change is
/// one subtraction of two numbers the server already gave. Nothing is invented,
/// and nothing is added up from a subtotal.
library;

/// One way to pay a total in cash: the note the customer hands over.
///
/// There is no change figure here, on purpose. Change is the rider's own float
/// at the door, the app never learns it, and a number this card printed would be
/// a promise the system cannot keep. The card says what to have ready and stops
/// there.
class CashPaymentOption {
  const CashPaymentOption({required this.cashPiasters, required this.isExact});

  /// What the customer hands over, in integer piasters.
  final int cashPiasters;

  /// The total itself, to the piaster.
  final bool isExact;

  /// Value equality: the view model builds the list once per build and the
  /// widget asks which entry is chosen, so two entries for the same amount must
  /// be the same entry. Without this the chosen chip never drew as chosen.
  @override
  bool operator ==(Object other) =>
      other is CashPaymentOption &&
      other.cashPiasters == cashPiasters &&
      other.isExact == isExact;

  @override
  int get hashCode => Object.hash(cashPiasters, isExact);
}

/// The cash options for an order total.
abstract final class CashAtTheDoor {
  /// The steps cash is counted in here: fifty pounds, then a hundred.
  static const int stepFiftyPiasters = 5000;
  static const int stepHundredPiasters = 10000;

  /// The ways to pay [totalPiasters] in cash: the exact amount first, then the
  /// next fifty and the next hundred above it.
  ///
  /// An amount that is already the total is not offered twice, so a total that
  /// is already a round fifty or hundred offers the exact amount alone. A total
  /// of zero or less is nothing to pay, and has no options at all rather than a
  /// chip for zero.
  static List<CashPaymentOption> optionsFor(int totalPiasters) {
    if (totalPiasters <= 0) return const [];
    final options = <CashPaymentOption>[
      CashPaymentOption(cashPiasters: totalPiasters, isExact: true),
    ];
    for (final step in const [stepFiftyPiasters, stepHundredPiasters]) {
      final rounded = _roundUp(totalPiasters, step);
      if (rounded == totalPiasters) continue;
      if (options.any((option) => option.cashPiasters == rounded)) continue;
      options.add(CashPaymentOption(cashPiasters: rounded, isExact: false));
    }
    return options;
  }

  static int _roundUp(int value, int step) => ((value + step - 1) ~/ step) * step;
}
