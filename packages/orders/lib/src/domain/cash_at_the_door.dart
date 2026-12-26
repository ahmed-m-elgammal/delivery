/// Cash at the door: the money the customer hands the rider, and the change
/// that comes back.
///
/// Cash on delivery is the only method v1 takes (AGENTS.md rule 6), and the
/// order's own total is the only number involved: every option here is that
/// total rounded up to a step a hand of cash is counted in, so the change is
/// one subtraction of two numbers the server already gave. Nothing is invented,
/// and nothing is added up from a subtotal.
library;

/// One way to pay a total in cash: what is handed over and what comes back.
class CashPaymentOption {
  const CashPaymentOption({
    required this.cashPiasters,
    required this.changePiasters,
    required this.isExact,
  });

  /// What the customer hands the rider, in integer piasters.
  final int cashPiasters;

  /// What the rider hands back: [cashPiasters] less the order's total.
  final int changePiasters;

  /// The total itself, so nothing comes back.
  final bool isExact;
}

/// The cash options for an order total.
abstract final class CashAtTheDoor {
  /// The steps cash is counted in here: fifty pounds, then a hundred.
  static const int stepFiftyPiasters = 5000;
  static const int stepHundredPiasters = 10000;

  /// The ways to pay [totalPiasters] in cash: the exact amount first, then the
  /// next fifty and the next hundred above it.
  ///
  /// An option that gives no change is not offered - the exact amount already
  /// says the same thing once - so a total that is already round offers the
  /// exact amount alone. A total of zero or less is nothing to pay, and has no
  /// options at all rather than a chip for zero.
  static List<CashPaymentOption> optionsFor(int totalPiasters) {
    if (totalPiasters <= 0) return const [];
    final options = <CashPaymentOption>[
      CashPaymentOption(
        cashPiasters: totalPiasters,
        changePiasters: 0,
        isExact: true,
      ),
    ];
    for (final step in const [stepFiftyPiasters, stepHundredPiasters]) {
      final rounded = _roundUp(totalPiasters, step);
      if (rounded == totalPiasters) continue;
      if (options.any((option) => option.cashPiasters == rounded)) continue;
      options.add(
        CashPaymentOption(
          cashPiasters: rounded,
          changePiasters: rounded - totalPiasters,
          isExact: false,
        ),
      );
    }
    return options;
  }

  static int _roundUp(int value, int step) => ((value + step - 1) ~/ step) * step;
}
