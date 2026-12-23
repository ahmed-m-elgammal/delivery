import '../domain/balance_failure.dart';
import '../domain/balance_repository.dart';
import '../domain/balance_statement.dart';

/// A balance in memory, for tests and for a build with no backend: the same
/// shape the server answers, so a screen test exercises the real screen.
class InMemoryBalanceRepository implements BalanceRepository {
  InMemoryBalanceRepository({
    this.balancePiasters = 0,
    List<BalanceEntry>? rows,
    List<BalanceWithdrawal>? withdrawals,
  }) : _rows = [...?rows],
       _withdrawals = [...?withdrawals];

  int balancePiasters;
  final List<BalanceEntry> _rows;
  final List<BalanceWithdrawal> _withdrawals;

  /// Set to make the next request fail with this code.
  WithdrawalFailure? failNext;

  @override
  Future<BalanceStatement> fetch() async {
    if (failReads) throw const BalanceFailure(WithdrawalFailure.failed);
    return _statement();
  }

  /// The amount and number the last request carried, so a test can assert what
  /// the sheet actually parsed out of what was typed.
  int? lastAmountPiasters;
  String? lastNumber;

  @override
  Future<WithdrawalRequested> requestWithdrawal({
    required int amountPiasters,
    required String number,
  }) async {
    lastAmountPiasters = amountPiasters;
    lastNumber = number;
    final failure = failNext;
    failNext = null;
    if (failure != null) throw BalanceFailure(failure);
    if (amountPiasters <= 0 || amountPiasters > balancePiasters) {
      throw const BalanceFailure(WithdrawalFailure.tooMuch);
    }
    if (!RegExp(r'^01[0125][0-9]{8}$').hasMatch(number)) {
      throw const BalanceFailure(WithdrawalFailure.badNumber);
    }
    final at = DateTime.now();
    final id = 'w${_withdrawals.length + 1}';
    _withdrawals.add(
      BalanceWithdrawal(
        id: id,
        amountPiasters: amountPiasters,
        destination: number,
        status: 'requested',
        requestedAt: at,
      ),
    );
    balancePiasters -= amountPiasters;
    _rows.insert(
      0,
      BalanceEntry(
        id: 'e${_rows.length + 1}',
        at: at,
        reason: BalanceReason.withdrawalRequested,
        amountPiasters: -amountPiasters,
      ),
    );
    return WithdrawalRequested(
      id: id,
      amountPiasters: amountPiasters,
      destination: number,
      requestedAt: at,
      balancePiasters: balancePiasters,
    );
  }

  /// Set to make the next read fail, so a test can prove that a request which
  /// landed is not reported as a failure because the re-read did not.
  bool failReads = false;

  @override
  Future<int> balance() async => balancePiasters;

  @override
  Future<List<BalanceWithdrawal>> withdrawals() async {
    if (failReads) throw const BalanceFailure(WithdrawalFailure.failed);
    return [..._withdrawals];
  }

  BalanceStatement _statement() =>
      BalanceStatement(balancePiasters: balancePiasters, rows: [..._rows]);
}
