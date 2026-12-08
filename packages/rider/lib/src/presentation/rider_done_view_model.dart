import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../domain/rider_account.dart';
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
  RiderDoneViewModel({
    required this.statements,
    this.pageSize = 30,
    this.services,
    this.freshFor = AppDuration.moneyFresh,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final RiderStatementRepository statements;

  /// The account seam, for the support number the settle line dials. Null on a
  /// build without one, which hides the line rather than offering a dead tap.
  final RiderAccountServices? services;

  /// Rows asked for per page (spec 4: thirty). The server clamps to 1..100.
  final int pageSize;

  /// How old the figures may be before entering the tab reads them again.
  final Duration freshFor;

  final DateTime Function() _clock;
  DateTime? _loadedAt;

  RiderDoneStatus _status = RiderDoneStatus.loading;
  RiderStatement? _statement;
  List<RiderLedgerRow> _rows = const [];
  List<RiderLedgerRow> _entries = const [];
  bool _stale = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _moreFailed = false;
  bool _disposed = false;

  /// Bumped by every [load]. A page in flight belongs to the generation that
  /// asked for it, so a refresh that lands first voids it. Without this, three
  /// entries arriving while "see older" is open leave 98, 97 and 96 missing
  /// from a screen that shows 103..99 and then 95..91, and nothing says so.
  int _generation = 0;

  RiderSupport? _support;

  /// The one support read this view model ever makes.
  Future<void>? _supportRead;

  RiderDoneStatus get status => _status;
  RiderStatement? get statement => _statement;
  List<RiderLedgerRow> get rows => _rows;

  /// The lines the screen draws: one per order, and one per row that belongs to
  /// no order.
  ///
  /// An order writes more than one ledger row - cash per part, and one earning
  /// on the part delivered first - and the server puts the order's three
  /// figures on every one of them (0147), so drawing them all would print the
  /// same order three times with the same numbers. The newest row for an order
  /// stands for the order: it carries the latest time, and its figures are the
  /// whole order's whichever row they are read from. Nothing here adds or
  /// subtracts an amount.
  List<RiderLedgerRow> get entries => _entries;
  bool get stale => _stale;
  bool get loadingMore => _loadingMore;

  /// Another page exists: the last one came back full.
  bool get hasMore => _hasMore;

  /// The last "see older" failed. The button stays, so a tap tries again.
  bool get moreFailed => _moreFailed;

  /// The support line the profile also reads, once it has been read.
  RiderSupport get support =>
      _support ?? services?.support ?? const RiderSupport();

  /// Dials support when a number is configured and a dialler is wired. Null
  /// hides the settle line, which is the only honest thing to do with a line
  /// nobody can answer.
  VoidCallback? get callSupport {
    final dial = services?.onCall;
    final number = support.phone;
    if (dial == null || number == null) return null;
    return () => dial(number);
  }

  /// Re-reads the statement now, whatever is on screen. A pull to refresh, a
  /// retry and anything that could have moved the balance come through here.
  Future<void> load() async {
    final generation = ++_generation;
    try {
      final page = await statements.load(limit: pageSize);
      if (generation != _generation) return;
      _statement = page;
      _rows = page.rows;
      _rebuildEntries();
      _hasMore = page.rows.length >= pageSize;
      _moreFailed = false;
      _stale = false;
      _loadedAt = _clock();
      // the list was replaced, so any page in flight has nothing to append to
      _loadingMore = false;
      _status = RiderDoneStatus.ready;
    } on Object {
      if (generation != _generation) return;
      _loadingMore = false;
      if (_statement == null) {
        _status = RiderDoneStatus.error;
      } else {
        _stale = true;
      }
    }
    // The figure is in hand: paint it now. The support number is a separate
    // read and must never hold up the number this screen exists to show.
    _notify();
    _loadSupport();
  }

  /// Read once per view model, best effort, and never in the way of the money
  /// read. Its own notify paints the settle line when it lands, so the first
  /// paint costs one round trip and not two.
  void _loadSupport() {
    final services = this.services;
    if (services == null) return;
    _supportRead ??= () async {
      try {
        final support = await services.account.loadSupport();
        if (_disposed) return;
        _support = support;
        _notify();
      } on Object {
        // no contacts: the line stays hidden
      }
    }();
  }

  Future<void> retry() {
    _status = RiderDoneStatus.loading;
    _notify();
    return load();
  }

  /// The tab was shown again. Reads only if the figures on screen are older
  /// than [freshFor]: flicking between Now and Done is then one read, while a
  /// figure that could have moved is read the moment the tab opens.
  Future<void> loadIfStale() async {
    final loadedAt = _loadedAt;
    if (_statement != null &&
        loadedAt != null &&
        _clock().difference(loadedAt) < freshFor) {
      return;
    }
    return load();
  }

  /// One more page under the ones already shown. The cursor is the last row's
  /// id, which is what the statement pages by; the header figure is all-time
  /// and a page never touches it.
  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore || _rows.isEmpty) return;
    final generation = _generation;
    final cursor = _rows.last.id;
    _loadingMore = true;
    _moreFailed = false;
    _notify();
    try {
      final page = await statements.load(limit: pageSize, before: cursor);
      // a refresh replaced the list while this page was in flight: appending
      // it now would write rows into a list they were not computed against
      if (generation != _generation) return;
      _rows = [..._rows, ...page.rows];
      _rebuildEntries();
      // a page shorter than asked for is the last one
      _hasMore = page.rows.length >= pageSize;
    } on Object {
      if (generation != _generation) return;
      _moreFailed = true;
    }
    _loadingMore = false;
    _notify();
  }

  void _rebuildEntries() {
    // keyed on the order's id, not on its code: the code is what a rider reads
    // aloud, and two orders sharing one would collapse into a single line with
    // one of them silently gone.
    final seen = <Object>{};
    _entries = [
      for (final row in _rows)
        if (row.orderKey == null || seen.add(row.orderKey!)) row,
    ];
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
