import 'package:flutter/foundation.dart';

import '../domain/rider_statement.dart';

enum RiderDoneStatus { loading, ready, error }

/// The Done tab: the rider's net position and the ledger under it, one page at
/// a time. Read when the rider home opens and on pull to refresh, never on the
/// orders poll.
///
/// [statement] is the ledger's own answer and nothing here recomputes it;
/// [rows] is a window on the same ledger and is never added up, because a page
/// is not the complete set. A failed refresh over data keeps the data and marks
/// it stale; a failed first read is an error, because printing a zero balance
/// would say "square" when the truth is "unknown".
class RiderDoneViewModel extends ChangeNotifier {
  RiderDoneViewModel({required this.statements, this.pageSize = 30});

  final RiderStatementRepository statements;

  /// Rows asked for per page (spec 4: thirty). The server clamps to 1..100.
  final int pageSize;

  RiderDoneStatus _status = RiderDoneStatus.loading;
  RiderStatement? _statement;
  List<RiderLedgerRow> _rows = const [];
  bool _stale = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _moreFailed = false;
  bool _disposed = false;

  RiderDoneStatus get status => _status;
  RiderStatement? get statement => _statement;
  List<RiderLedgerRow> get rows => _rows;
  bool get stale => _stale;
  bool get loadingMore => _loadingMore;

  /// Another page exists: the last one came back full.
  bool get hasMore => _hasMore;

  /// The last "see older" failed. The button stays, so a tap tries again.
  bool get moreFailed => _moreFailed;

  Future<void> load() async {
    try {
      final page = await statements.load(limit: pageSize);
      _statement = page;
      _rows = page.rows;
      _hasMore = page.rows.length >= pageSize;
      _moreFailed = false;
      _stale = false;
      _status = RiderDoneStatus.ready;
    } on Object {
      if (_statement == null) {
        _status = RiderDoneStatus.error;
      } else {
        _stale = true;
      }
    }
    _notify();
  }

  Future<void> retry() {
    _status = RiderDoneStatus.loading;
    _notify();
    return load();
  }

  /// One more page under the ones already shown. The cursor is the last row's
  /// id, which is what the statement pages by; the header figure is all-time
  /// and a page never touches it.
  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore || _rows.isEmpty) return;
    _loadingMore = true;
    _moreFailed = false;
    _notify();
    try {
      final page = await statements.load(limit: pageSize, before: _rows.last.id);
      _rows = [..._rows, ...page.rows];
      // a page shorter than asked for is the last one
      _hasMore = page.rows.length >= pageSize;
    } on Object {
      _moreFailed = true;
    }
    _loadingMore = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
