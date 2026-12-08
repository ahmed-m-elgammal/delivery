import 'package:flutter/foundation.dart';

import '../domain/rider_history.dart';

enum RiderHistoryStatus { loading, ready, error }

/// The History tab: what the rider has finished, one page at a time.
///
/// It reads on entry and on pull to refresh, never on the orders poll: a
/// finished delivery is the least urgent thing on this screen, and the live
/// list is the one that has to keep up. A failed refresh over data keeps the
/// data and marks it stale; a failed first read is an error, because an empty
/// list would say "you have finished nothing" about a history nobody read.
class RiderHistoryViewModel extends ChangeNotifier {
  RiderHistoryViewModel({required this.history, this.pageSize = 30});

  final RiderHistoryRepository history;

  /// Rows asked for per page. The server clamps to 1..100.
  final int pageSize;

  RiderHistoryStatus _status = RiderHistoryStatus.loading;
  List<RiderHistoryEntry> _rows = const [];
  bool _stale = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _moreFailed = false;
  bool _disposed = false;

  /// Bumped by every [load]: a page in flight belongs to the generation that
  /// asked for it, so a refresh that lands first voids it.
  int _generation = 0;

  RiderHistoryStatus get status => _status;
  List<RiderHistoryEntry> get rows => _rows;
  bool get stale => _stale;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  bool get moreFailed => _moreFailed;

  Future<void> load() async {
    final generation = ++_generation;
    try {
      final page = await history.load(limit: pageSize);
      if (generation != _generation) return;
      _rows = page.rows;
      _hasMore = page.rows.length >= pageSize;
      _moreFailed = false;
      _stale = false;
      _loadingMore = false;
      _status = RiderHistoryStatus.ready;
    } on Object {
      if (generation != _generation) return;
      _loadingMore = false;
      if (_rows.isEmpty) {
        _status = RiderHistoryStatus.error;
      } else {
        _stale = true;
      }
    }
    _notify();
  }

  Future<void> retry() {
    _status = RiderHistoryStatus.loading;
    _notify();
    return load();
  }

  /// One more page under the ones already shown, keyed on the last row's id.
  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore || _rows.isEmpty) return;
    final generation = _generation;
    final cursor = _rows.last.id;
    _loadingMore = true;
    _moreFailed = false;
    _notify();
    try {
      final page = await history.load(limit: pageSize, before: cursor);
      if (generation != _generation) return;
      _rows = [..._rows, ...page.rows];
      _hasMore = page.rows.length >= pageSize;
    } on Object {
      if (generation != _generation) return;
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
