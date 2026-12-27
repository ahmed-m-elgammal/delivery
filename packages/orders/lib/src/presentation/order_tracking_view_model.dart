import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;
import 'package:core/core.dart';

import '../domain/cancel_refusal.dart';
import '../domain/cash_at_the_door.dart';
import '../domain/order_live_updates.dart';
import '../domain/order_tracking.dart';
import '../domain/orders_repository.dart';

/// Order tracking screen state (tasks 5.12). The view renders this and
/// forwards events; no business logic or navigation lives in the view.
class OrderTrackingViewModel extends ChangeNotifier {
  OrderTrackingViewModel({
    required this._repository,
    this._live,
  }) {
    _repository.revision.addListener(_refetch);
  }

  final OrdersRepository _repository;

  /// Realtime on the customer's own order, when the composition root has one.
  final LiveOrderSource? _live;

  /// The open subscription; cancelled when the screen closes.
  OrderLiveSubscription? _subscription;

  /// Which read is the newest. Two can overlap, and the older one must not win.
  int _readGeneration = 0;

  OrderTrackingDetail? _detail;
  bool _loaded = false;
  bool _failed = false;
  bool _offline = false;
  bool _cancelling = false;
  CancelRefusal? _refusal;
  bool _disposed = false;
  int _selectedPart = 0;
  int? _selectedCashPiasters;

  @override
  void dispose() {
    _disposed = true;
    _repository.revision.removeListener(_refetch);
    final subscription = _subscription;
    _subscription = null;
    // stop listening as the screen closes: no channel outlives its screen
    if (subscription != null) unawaited(subscription.cancel());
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

  /// True when the last failure was a connection failure, so the screen
  /// shows the offline state instead of the generic error (tasks 5.21).
  bool get offline => _offline;

  /// Selected vendor tab (one tab per vendor part when there is more
  /// than one).
  int get selectedPart => _selectedPart;

  /// Customer cancel (rules-v1 6.1, 6.4): the detail decides from the order's
  /// state, and a refusal the server has already given closes the row too -
  /// offering the button again after a shop has taken the order is offering a
  /// tap that can only fail.
  bool get cancelAvailable =>
      !_cancelling &&
      !(_refusal?.closes ?? false) &&
      (_detail?.cancelAvailable ?? false);

  /// A cancel call is in flight.
  bool get cancelling => _cancelling;

  /// The last cancel call failed (inline error, can retry).
  /// The last cancel is worth retrying: a dropped connection, a timeout, an
  /// answer we do not recognise. A refusal the server explained is not this -
  /// it closes the row with its own reason instead.
  bool get cancelFailed => _refusal == CancelRefusal.retry;

  /// The server's answer to the last cancel, when it refused one: what the row
  /// closes on, so it says why rather than offering the same tap again.
  CancelRefusal? get cancelRefusal => _refusal;

  /// First load. Called once by the view; after it, status updates arrive
  /// from the live subscription on the customer's own order.
  /// How this order can be paid in cash at the door, from the server's total.
  ///
  /// The screen draws the breakdown and the change; which amounts are worth
  /// offering is a money rule, so it lives here and in the domain, not in the
  /// widget.
  List<CashPaymentOption> get cashOptions {
    final detail = _detail;
    if (detail == null) return const [];
    return CashAtTheDoor.optionsFor(detail.totalPiasters);
  }

  /// Which of [cashOptions] the customer picked; the first when they have not
  /// picked, and -1 when the order has no total to pay.
  ///
  /// Derived from the amount, not stored as an index: a refetch that re-prices
  /// the order rebuilds the list, and an index would then point at a different
  /// note. The pick is cleared outright on every new read (see [_refetch]).
  int get selectedCashIndex {
    final options = cashOptions;
    if (options.isEmpty) return -1;
    final index = options.indexWhere(
      (option) => option.cashPiasters == _selectedCashPiasters,
    );
    return index < 0 ? 0 : index;
  }

  /// The cash option the customer picked, or the first one. Null when the
  /// order has no total to pay.
  CashPaymentOption? get selectedCash {
    final index = selectedCashIndex;
    return index < 0 ? null : cashOptions[index];
  }

  /// Picks a cash option; the line under the chips follows it.
  void selectCash(int index) {
    final options = cashOptions;
    if (index < 0 || index >= options.length) return;
    final amount = options[index].cashPiasters;
    if (amount == _selectedCashPiasters) return;
    _selectedCashPiasters = amount;
    _emit();
  }

  Future<void> load() async {
    if (_loaded) return;
    await _refetch();
    await _startLive();
  }

  /// Opens the subscription once, and only when there is a live order to
  /// watch. A failure here leaves the read the screen already has.
  Future<void> _startLive() async {
    final live = _live;
    if (live == null || _subscription != null || _disposed) return;
    // nothing live means nothing to watch
    if (_detail == null) return;
    try {
      final subscription = await live.watchActiveOrder(_onLiveChange);
      if (subscription == null) return;
      if (_disposed) {
        await subscription.cancel();
        return;
      }
      _subscription = subscription;
      // the subscription is live now, so a change written between the first
      // read and this confirmation reached neither: read once more to close
      // that window. One extra read at connect, not a poll
      if (!_disposed) await _refetch();
    } catch (_) {
      // live updates are an improvement, not the read: the screen keeps the
      // snapshot it loaded
    }
  }

  /// A change on the customer's own order: refetch the tracking read.
  void _onLiveChange() {
    if (_disposed) return;
    unawaited(_refetch());
  }

  Future<void> _refetch() async {
    // two reads can be in the air at once now (the connect read and one an
    // event triggered), and they can finish in either order. Only the newest
    // may land: an older read returning late would put a stale step back on the
    // screen, which is the very thing the connect read was added to stop.
    final generation = ++_readGeneration;
    try {
      final detail = await _repository.fetchActiveOrderTracking();
      if (_disposed || generation != _readGeneration) return;
      _detail = detail;
      // a new read is a new set of amounts: the note the customer picked on the
      // old one says nothing about this one
      _selectedCashPiasters = null;
      _failed = false;
      final partCount = _detail?.parts.length ?? 0;
      if (_selectedPart >= partCount) _selectedPart = 0;
    } catch (error) {
      if (_disposed || generation != _readGeneration) return;
      _failed = true;
      _offline = isOfflineFailure(error);
    }
    _loaded = true;
    _emit();
  }

  /// Error-state retry.
  Future<void> retry() async {
    _failed = false;
    _offline = false;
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
    _refusal = null;
    _emit();
    try {
      await _repository.cancelOrder();
    } on CancelRefused catch (refused) {
      // the server said no and said why: the row closes with that reason
      _refusal = refused.refusal;
    } catch (_) {
      // anything else - a dropped connection, a timeout, an answer we do not
      // recognise - is worth another try, and only that
      _refusal = CancelRefusal.retry;
    }
    _cancelling = false;
    _emit();
  }
}
