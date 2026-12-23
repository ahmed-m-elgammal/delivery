/// Why a balance row exists. The server sends the code; the screen owns the
/// words (AGENTS.md rule 2).
enum BalanceReason {
  refundOrder,
  refundMessage,
  orderPayment,
  withdrawalRequested,
  withdrawalCancelled,
  adminCredit,
  unknown;

  static BalanceReason fromCode(String? code) => switch (code) {
    'refund_order' => BalanceReason.refundOrder,
    'refund_message' => BalanceReason.refundMessage,
    'order_payment' => BalanceReason.orderPayment,
    'withdrawal_requested' => BalanceReason.withdrawalRequested,
    'withdrawal_cancelled' => BalanceReason.withdrawalCancelled,
    'admin_credit' => BalanceReason.adminCredit,
    _ => BalanceReason.unknown,
  };
}

/// One movement in the balance: positive credits it, negative spends it.
class BalanceEntry {
  const BalanceEntry({
    required this.id,
    required this.at,
    required this.reason,
    required this.amountPiasters,
    this.orderCode,
    this.withdrawalId,
  });

  final String id;
  final DateTime at;
  final BalanceReason reason;
  final int amountPiasters;

  /// The order this row belongs to, when it has one: a refund or a payment
  /// says which order, a withdrawal does not.
  final String? orderCode;

  /// The withdrawal this row is, when it is one: a request and its return both
  /// point at it, so the row can say where the money is without a second list.
  final String? withdrawalId;
}

/// The balance and what it is made of. The balance is the server's sum of the
/// rows; nothing here adds them up on the phone.
class BalanceStatement {
  const BalanceStatement({required this.balancePiasters, required this.rows});

  final int balancePiasters;
  final List<BalanceEntry> rows;

  bool get isEmpty => rows.isEmpty;
}

/// A request to send the money back, tracked from the moment it is asked for
/// until an admin marks it sent.
class BalanceWithdrawal {
  const BalanceWithdrawal({
    required this.id,
    required this.amountPiasters,
    required this.destination,
    required this.status,
    required this.requestedAt,
    this.sentAt,
  });

  final String id;
  final int amountPiasters;
  final String destination;

  /// requested, sent or cancelled.
  final String status;
  final DateTime requestedAt;
  final DateTime? sentAt;

  bool get isOpen => status == 'requested';
}

/// What the request itself answered: the money has already left the balance at
/// the moment this comes back, so the screen never has to ask again to know the
/// request landed.
class WithdrawalRequested {
  const WithdrawalRequested({
    required this.id,
    required this.amountPiasters,
    required this.destination,
    required this.requestedAt,
    required this.balancePiasters,
  });

  final String id;
  final int amountPiasters;
  final String destination;
  final DateTime requestedAt;
  final int balancePiasters;
}

/// Why a withdrawal request was refused, in the codes the screen turns into a
/// line. [tooMuch] and [badNumber] are the server's own answers; [failed] is
/// everything else (no session, no network, a server that did not answer).
enum WithdrawalFailure { tooMuch, badNumber, failed }
