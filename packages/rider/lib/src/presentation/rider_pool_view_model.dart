import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../domain/rider_order.dart';
import '../domain/rider_pool.dart';

enum RiderPoolStatus {
  loading,
  ready,
  error,
  notARider,
  signedOut,
  vendorRider,
}

/// Why a claim did not go through. Every one came back from the server as a
/// refusal; none was decided on the phone.
enum PoolClaimFailure { taken, capReached, offline, vendorRider, failed }

/// The open pool: what is waiting for a rider, re-read on its own timer (the
/// same [AppDuration.listRefresh] as the home list, but a separate timer), and
/// the claim that takes one order. A claim re-reads the pool, and the home list
/// via the section's onClaimed.
///
/// The cap is enforced in the database in the claim's transaction (0109);
/// [atCap] only lets the screen say so before the tap.
class RiderPoolViewModel extends ChangeNotifier {
  RiderPoolViewModel({
    required this.pool,
    this.pollEvery = AppDuration.listRefresh,
  });

  final RiderPoolRepository pool;
  final Duration pollEvery;

  RiderPoolStatus _status = RiderPoolStatus.loading;
  RiderPoolSnapshot? _snapshot;
  bool _stale = false;
  bool _disposed = false;
  Future<void>? _inflight;
  Timer? _timer;
  final Set<String> _claiming = {};
  PoolClaimFailure? _claimFailure;

  RiderPoolStatus get status => _status;
  List<RiderPoolOrder> get orders => _snapshot?.orders ?? const [];
  bool get online => _snapshot?.online ?? false;
  bool get atCap => _snapshot?.atCap ?? false;
  DateTime? get serverTime => _snapshot?.serverTime;
  bool get stale => _stale;
  PoolClaimFailure? get claimFailure => _claimFailure;

  bool isClaiming(String orderId) => _claiming.contains(orderId);

  /// The order a pool push named, while the section is pointing at it.
  String? get focusOrderId => _focusOrderId;
  String? _focusOrderId;

  /// True when the order a push named is no longer open: another rider took
  /// it, or it was cancelled. The screen says so instead of showing nothing.
  bool get focusGone => _focusGone;
  bool _focusGone = false;

  /// A tap on a pool push: read the pool and say whether that order is still
  /// there. The server's own claim answer is still the only thing that decides
  /// a claim; this only decides what the screen says.
  Future<void> focus(String orderId) async {
    if (_disposed) return;
    _focusOrderId = orderId;
    _focusGone = false;
    notifyListeners();
    await refresh();
    if (_disposed) return;
    // A read that failed is not an answer about this order. Saying it was taken
    // would tell a rider on a bad connection that another rider beat him to an
    // order nobody took, so the question stays open and the screen shows the
    // failure instead.
    // A failed refresh keeps the last snapshot and sets stale instead of
    // changing the status, so both have to be checked: comparing against a list
    // that could not be re-read is how a rider on a dropped connection gets told
    // another rider took an order nobody took.
    if (_status != RiderPoolStatus.ready || _stale) {
      notifyListeners();
      return;
    }
    if (!orders.any((o) => o.orderId == orderId)) {
      _focusGone = true;
      _focusOrderId = null;
    }
    notifyListeners();
  }



  Future<void> start() async {
    _timer ??= Timer.periodic(pollEvery, (_) => refresh());
    await refresh();
  }

  Future<void> refresh() {
    if (_disposed) return Future.value();
    return _inflight ??= _read().whenComplete(() => _inflight = null);
  }

  Future<void> _read() async {
    // a fresh read answers the push question again: the note about an order
    // that had gone is not kept past the next tick
    _focusGone = false;
    try {
      _snapshot = await pool.load().timeout(AppDuration.listReadTimeout);
      _stale = false;
      _status = RiderPoolStatus.ready;
    } on NotSignedInException {
      _snapshot = null;
      _status = RiderPoolStatus.signedOut;
    } on NotARiderException {
      _snapshot = null;
      _status = RiderPoolStatus.notARider;
    } on PoolVendorRiderException {
      _snapshot = null;
      _status = RiderPoolStatus.vendorRider;
    } catch (_) {
      if (_snapshot == null) {
        _status = RiderPoolStatus.error;
      } else {
        _stale = true;
      }
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> retry() {
    _status = RiderPoolStatus.loading;
    notifyListeners();
    return refresh();
  }

  /// Takes one order. True when it is this rider's now. The pool is re-read
  /// either way: a refusal means someone else's claim landed.
  Future<bool> claim(String orderId) async {
    if (_disposed || _claiming.contains(orderId)) return false;
    _claiming.add(orderId);
    _claimFailure = null;
    notifyListeners();
    var taken = false;
    try {
      await pool.claim(orderId).timeout(AppDuration.listReadTimeout);
      taken = true;
    } on PoolTakenException {
      _claimFailure = PoolClaimFailure.taken;
    } on PoolCapException {
      _claimFailure = PoolClaimFailure.capReached;
    } on PoolOfflineException {
      _claimFailure = PoolClaimFailure.offline;
    } on PoolVendorRiderException {
      _claimFailure = PoolClaimFailure.vendorRider;
    } on NotSignedInException {
      _status = RiderPoolStatus.signedOut;
    } on NotARiderException {
      _status = RiderPoolStatus.notARider;
    } catch (_) {
      _claimFailure = PoolClaimFailure.failed;
    } finally {
      _claiming.remove(orderId);
    }
    await refresh();
    if (!_disposed) notifyListeners();
    return taken;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
