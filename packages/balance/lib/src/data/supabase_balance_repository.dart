import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/balance_failure.dart';
import '../domain/balance_repository.dart';
import '../domain/balance_statement.dart';

/// The balance on the signed-in session. Every call is a function with
/// auth.uid() inside it, so nothing here filters by user id: a customer can
/// only ever read and move his own money.
class SupabaseBalanceRepository implements BalanceRepository {
  SupabaseBalanceRepository(this._client);

  factory SupabaseBalanceRepository.initialized() =>
      SupabaseBalanceRepository(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  Future<BalanceStatement> fetch() async {
    final answer =
        await _client.rpc('customer_balance_statement') as Map<String, dynamic>;
    return _statement(answer);
  }

  @override
  Future<WithdrawalRequested> requestWithdrawal({
    required int amountPiasters,
    required String number,
  }) async {
    try {
      final answer =
          await _client.rpc('request_balance_withdrawal', params: {
                'p_amount': amountPiasters,
                'p_number': number,
              })
              as Map<String, dynamic>;
      return WithdrawalRequested(
        id: answer['withdrawalId'] as String,
        amountPiasters: (answer['amountPiasters'] as num).toInt(),
        destination: answer['destination'] as String? ?? number,
        requestedAt: DateTime.parse(answer['requestedAt'] as String).toLocal(),
        balancePiasters: (answer['balancePiasters'] as num).toInt(),
      );
    } on PostgrestException catch (error) {
      // the server answers a code, so the screen can say the one thing that is
      // wrong instead of "try again": a wrong number retried is the same wrong
      // number
      throw BalanceFailure(withdrawalFailureFor(error.message));
    }
  }

  @override
  Future<int> balance() async => (await fetch()).balancePiasters;

  @override
  Future<List<BalanceWithdrawal>> withdrawals() async {
    final answer =
        await _client.rpc('customer_balance_my_withdrawals') as Map<String, dynamic>;
    final rows = (answer['rows'] as List?) ?? const [];
    return rows
        .cast<Map<String, dynamic>>()
        .map(
          (row) => BalanceWithdrawal(
            id: row['id'] as String,
            amountPiasters: (row['amountPiasters'] as num).toInt(),
            destination: row['destination'] as String? ?? '',
            status: row['status'] as String? ?? 'requested',
            requestedAt: DateTime.parse(row['requestedAt'] as String).toLocal(),
            sentAt: row['sentAt'] == null
                ? null
                : DateTime.parse(row['sentAt'] as String).toLocal(),
          ),
        )
        .toList();
  }

  BalanceStatement _statement(Map<String, dynamic> answer) {
    final rows = (answer['rows'] as List?) ?? const [];
    return BalanceStatement(
      balancePiasters: (answer['balancePiasters'] as num?)?.toInt() ?? 0,
      rows: rows.cast<Map<String, dynamic>>().map((row) {
        return BalanceEntry(
          id: row['id'] as String,
          at: DateTime.parse(row['at'] as String).toLocal(),
          reason: BalanceReason.fromCode(row['reason'] as String?),
          amountPiasters: (row['amountPiasters'] as num).toInt(),
          orderCode: row['orderCode'] as String?,
          withdrawalId: row['withdrawalId'] as String?,
        );
      }).toList(),
    );
  }
}
