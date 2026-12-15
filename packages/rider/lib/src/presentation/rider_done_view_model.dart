import 'dart:async';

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

  /// How many pages [load] may read to reach back past midnight for the today
  /// figure. Six is 180 rows, about ninety deliveries: a day that does not fit
  /// is a day the screen reports as a floor rather than page through forever.
  static const int _todayPageCap = 6;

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

  /// What he earned today, and over every entry the app has loaded, both read
  /// off the same ledger the rows come from.
  int _todayEarned = 0;
  int _periodEarned = 0;
  DateTime? _periodStart;
  bool _todayComplete = true;

  /// The pages read behind the first one, while they are being read. Exposed
  /// so a test can wait for the whole day instead of guessing at a delay.
  Future<void>? _paging;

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

  /// The pages behind the first one. [load] returns after the first paint, so
  /// this is how anything that needs the whole day waits for it.
  Future<void> get paging => _paging ?? Future<void>.value();

  /// What he made today: the sum of the orders' own earned figures on the
  /// entries dated today, never the ledger's all-time `earned`, which answers a
  /// different question.
  int get todayEarnedPiasters => _todayEarned;

  /// What he made over the entries the app has loaded. Its start is
  /// [periodStart], printed beside it, because a window with no edges on screen
  /// is a number a rider cannot check.
  int get periodEarnedPiasters => _periodEarned;

  /// The first day [periodEarnedPiasters] covers: the oldest entry loaded.
  DateTime? get periodStart => _periodStart;

  /// False when the pages loaded do not reach back past midnight, so today's
  /// figure is a floor rather than the whole day. Only a ledger with more rows
  /// in it than [_todayPageCap] pages can do that.
  bool get todayComplete => _todayComplete;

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
      // a load that lost its generation stamps nothing: not the rows, not the
      // freshness, not the figure. The load that replaced it owns this state.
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
      // What the first page supports, which is the whole day on an ordinary
      // one and a floor on a busy one. Painted before the pages behind it are
      // read: on a long day the rider would otherwise wait through six
      // sequential statement calls, each recomputing the all-time aggregates,
      // before anything appeared.
      _sumEarnings();
    } on Exception {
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
    // Then page back for the rest of today and paint again when it lands. Not
    // awaited: a pull to refresh stops its spinner at the first paint, and a
    // busy day must not hold the screen - or the spinner - behind six
    // sequential statement calls. [paging] is how a caller that really needs
    // the whole day waits for it.
    _paging = _readToday(generation).catchError((
      Object error,
      StackTrace stack,
    ) {
      // A failure out here - the sum, the notify, anything the paging path
      // does after its own catch - must not become an unhandled future error
      // that only the zone sees. It is reported the way a real fault is, and
      // the figure stays the floor the first page painted.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'rider money tab',
        ),
      );
    });
  }

  /// Pages back until the loaded ledger reaches yesterday, so "today" is the
  /// whole day and not the part of it that fitted on the first page.
  ///
  /// A rider's day writes about two ledger rows per delivery, so thirty rows
  /// can be one busy afternoon. The loop stops the moment the oldest loaded
  /// entry is dated before today, which is the usual case after one or two
  /// pages, and never asks for more than [_todayPageCap] pages: a day that does
  /// not fit in that many leaves [todayComplete] false and the screen says the
  /// figure is a floor instead of printing a wrong number as a fact.
  Future<void> _readToday(int generation) async {
    var pages = 0;
    var read = false;
    try {
      while (_hasMore && pages < _todayPageCap) {
        final oldest = _entries.isEmpty ? null : _entries.last.displayAt;
        if (oldest == null || oldest.isBefore(startOfToday)) break;
        final page = await statements.load(
          limit: pageSize,
          before: _rows.last.id,
        );
        // a refresh landed while this page was in flight: the list it would
        // append to is gone, and the refresh computes the figures itself, so
        // this read writes nothing at all
        if (generation != _generation) return;
        if (page.rows.isEmpty) {
          _hasMore = false;
          break;
        }
        _rows = [..._rows, ...page.rows];
        _rebuildEntries();
        _hasMore = page.rows.length >= pageSize;
        pages++;
        read = true;
      }
    } on Exception {
      // The first page is in hand and the figure it holds is right: a page
      // that fails on the way back to midnight leaves today a floor, not the
      // whole screen an error. Only a failure the repository can raise is
      // caught here - an Error is a bug and must still surface.
    }
    if (generation != _generation) return;
    _sumEarnings();
    // Nothing came back: the first paint already showed this figure.
    if (read) _notify();
  }

  /// Today's earnings and the period's, off the entries on screen.
  ///
  /// The boundary of "today" is midnight on the phone's own calendar, the same
  /// boundary the day headers under this figure use: the app carries no time
  /// zone database, so the OS gives a rider in Egypt the Cairo day and the
  /// server's `ended_at` arrives on the device clock (AppInstant.parse). A
  /// server-side Cairo wall clock is the fix if this screen ever needs the day
  /// to be the company's rather than the phone's.
  ///
  /// Each entry is one order and carries its order's own `earned`, summed in
  /// SQL over the whole ledger (0147), so this adds one order once. A row that
  /// belongs to no order - a hand-in, a credit, a payout - carries no earning
  /// and adds nothing. Nothing here touches the ledger: it is a read of what
  /// the server already said.
  void _sumEarnings() {
    final from = startOfToday;
    var today = 0;
    var period = 0;
    DateTime? oldest;
    for (final entry in _entries) {
      final at = entry.displayAt;
      final earned = entry.earnedPiasters ?? 0;
      if (at == null) continue;
      period += earned;
      if (oldest == null || at.isBefore(oldest)) oldest = at;
      if (!at.isBefore(from)) today += earned;
    }
    _todayEarned = today;
    _periodEarned = period;
    _periodStart = oldest;
    _todayComplete = !_hasMore || (oldest != null && oldest.isBefore(from));
  }

  /// Midnight today, on the phone's calendar.
  DateTime get startOfToday {
    final now = _clock();
    return DateTime(now.year, now.month, now.day);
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
      _sumEarnings();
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
