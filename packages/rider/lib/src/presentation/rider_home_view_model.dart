import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../domain/rider_job.dart';
import '../domain/rider_order.dart';

enum RiderHomeStatus { loading, ready, error, notARider, signedOut }

/// The rider home list: loads the rider's open orders and re-reads them on a
/// timer (there is no push). A failed refresh keeps the last list and marks it
/// [stale]; only a first load with nothing to show becomes an error.
class RiderHomeViewModel extends ChangeNotifier {
  RiderHomeViewModel({
    required this._orders,
    this.pollEvery = AppDuration.listRefresh,
  });

  final RiderOrdersRepository _orders;
  final Duration pollEvery;

  RiderHomeStatus _status = RiderHomeStatus.loading;
  RiderOrdersSnapshot? _snapshot;
  bool _stale = false;
  bool _disposed = false;
  Future<void>? _inflight;
  Timer? _timer;

  RiderHomeStatus get status => _status;
  List<RiderOrder> get orders => _snapshot?.orders ?? const [];

  /// The same open bags, grouped into one job per order, which is what the
  /// home draws: one order is one job, even when it has two bags to collect.
  /// [orders] stays flat and part-shaped because push focus and cardFor are
  /// keyed by part id.
  List<RiderJob> get jobs {
    final flat = orders;
    if (identical(_jobsFor, flat)) return _jobs!;
    _jobsFor = flat;
    _jobs = groupIntoJobs(flat);
    return _jobs!;
  }

  List<RiderOrder>? _jobsFor;
  List<RiderJob>? _jobs;

  /// The card for this part, or null while it is not in the snapshot: a push
  /// can name a bag the list has not read yet, or one that left it.
  RiderOrder? cardFor(String partId) {
    for (final order in orders) {
      if (order.partId == partId) return order;
    }
    return null;
  }

  DateTime? get serverTime => _snapshot?.serverTime;

  /// The one "unfinished" answer from the last read: true, false, or null
  /// when not known (see [RiderOrdersSnapshot.unfinished]).
  bool? get unfinished => _snapshot?.unfinished;

  /// The server counts an unfinished order the list does not show.
  bool get unfinishedIsHidden =>
      _snapshot?.hasActivePart == true && orders.isEmpty;

  /// The last refresh failed; the list shown is older than it should be.
  bool get stale => _stale;

  Future<void> start() async {
    // The poll deliberately keeps running on the money tab: a rider parked
    // there can still take a live order, so stopping it on that tab was
    // considered and rejected. Only the background stops it.
    _timer ??= Timer.periodic(pollEvery, (_) => refresh());
    await refresh();
  }

  /// Stops the poll. Called while the app is in the background: a timer that
  /// keeps reading is data on a metered phone, not only battery. It is not
  /// stopped per tab - a rider on the money screen still has to see a delivery
  /// the moment it is assigned.
  void pause() {
    _timer?.cancel();
    _timer = null;
  }

  /// Starts the poll again and reads once, so the list is current the moment
  /// it is back on screen.
  Future<void> resume() async {
    if (_disposed) return;
    _timer ??= Timer.periodic(pollEvery, (_) => refresh());
    await refresh();
  }

  /// Re-reads the list. A call made while a read is in flight (the timer and a
  /// pull landing together) joins it, so one answer lands once.
  Future<void> refresh() {
    if (_disposed) return Future.value();
    return _inflight ??= _read().whenComplete(() => _inflight = null);
  }

  Future<void> _read() async {
    try {
      _snapshot = await _orders.load().timeout(AppDuration.listReadTimeout);
      _stale = false;
      _status = RiderHomeStatus.ready;
    } on NotSignedInException {
      _snapshot = null;
      _status = RiderHomeStatus.signedOut;
    } on NotARiderException {
      _snapshot = null;
      _status = RiderHomeStatus.notARider;
    } catch (_) {
      if (_snapshot == null) {
        _status = RiderHomeStatus.error;
      } else {
        _stale = true;
      }
    }
    if (!_disposed) notifyListeners();
  }

  /// Back to a loading state for the retry button.
  Future<void> retry() {
    _status = RiderHomeStatus.loading;
    notifyListeners();
    return refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
