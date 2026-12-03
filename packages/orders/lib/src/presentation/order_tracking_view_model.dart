import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../domain/order_tracking.dart';
import '../domain/orders_repository.dart';

/// Order tracking screen state (tasks 5.12). The view renders this and
/// forwards events; no business logic or navigation lives in the view.
class OrderTrackingViewModel extends ChangeNotifier {
  OrderTrackingViewModel({
    required this._repository,
    this._now = DateTime.now,
  }) {
    _repository.revision.addListener(_refetch);
  }

  final OrdersRepository _repository;

  /// Clock for the cancel window; tests pin it.
  final DateTime Function() _now;

  OrderTrackingDetail? _detail;
  bool _loaded = false;
  bool _failed = false;
  bool _cancelling = false;
  bool _cancelFailed = false;
  bool _disposed = false;
  int _selectedPart = 0;
  Timer? _windowTimer;

  @override
  void dispose() {
    _disposed = true;
    _windowTimer?.cancel();
    _repository.revision.removeListener(_refetch);
    super.dispose();
  }

  void _emit() {
    // async loads can finish after the view is gone (back pressed)
    if (!_disposed) notifyListeners();
  }

  /// Null while loading, and when nothing is live (see [isEmpty]).
  OrderTrackingDetail? get detail => _detail;

  /// True once a load finished with no live order: the view shows
  /// the designed empty state, not a spinner.
  bool get isEmpty => _loaded && !_failed && _detail == null;

  /// True when the last load failed (view shows the error state).
  bool get failed => _failed;

  /// Selected vendor tab (one tab per vendor part when there is more
  /// than one).
  int get selectedPart => _selectedPart;

  /// Customer cancel (rules-v1 6.1, 6.4): the detail decides, against
  /// the clock, so the control closes by itself when the window ends.
  bool get cancelAvailable =>
      !_cancelling && (_detail?.cancelAvailable(_now()) ?? false);

  /// A cancel call is in flight.
  bool get cancelling => _cancelling;

  /// The last cancel call failed (inline error, can retry).
  bool get cancelFailed => _cancelFailed;

  /// First load. Called once by the view; status updates arrive via
  /// the repository's revision listenable (Realtime later, 52847765).
  Future<void> load() async {
    if (_loaded) return;
    await _refetch();
  }

  Future<void> _refetch() async {
    try {
      _detail = await _repository.fetchActiveOrderTracking();
      _failed = false;
      final partCount = _detail?.parts.length ?? 0;
      if (_selectedPart >= partCount) _selectedPart = 0;
      _armWindowTimer();
    } catch (_) {
      _failed = true;
    }
    _loaded = true;
    _emit();
  }

  /// Wakes the view when the cancel window ends, so the control closes
  /// without any status event arriving.
  void _armWindowTimer() {
    _windowTimer?.cancel();
    final deadline = _detail?.cancelDeadline;
    if (deadline == null) return;
    final remaining = deadline.difference(_now());
    if (remaining.isNegative) return;
    _windowTimer = Timer(remaining, _emit);
  }

  /// Error-state retry.
  Future<void> retry() async {
    _failed = false;
    _loaded = false;
    _detail = null;
    _emit();
    await load();
  }

  /// Vendor tab selection.
  void selectPart(int index) {
    if (index == _selectedPart) return;
    _selectedPart = index;
    _emit();
  }

  /// Cancels the whole order after the view's confirmation. The
  /// refetch that follows the repository's revision bump shows the
  /// cancelled steps.
  Future<void> cancel() async {
    if (!cancelAvailable) return;
    _cancelling = true;
    _cancelFailed = false;
    _emit();
    try {
      await _repository.cancelOrder();
    } catch (_) {
      _cancelFailed = true;
    }
    _cancelling = false;
    _emit();
  }
}
