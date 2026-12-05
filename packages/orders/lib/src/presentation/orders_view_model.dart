import 'package:flutter/foundation.dart' hide Category;
import 'package:core/core.dart';

import '../domain/orders_repository.dart';
import '../domain/order.dart';
import '../domain/orders_data.dart';

/// Orders filter chips (wireframe 6-orders: All / Active / Delivered).
enum OrdersFilter { all, active, delivered }

/// Orders screen state. The view renders this and forwards events; no
/// business logic or navigation lives in the view.
class OrdersViewModel extends ChangeNotifier {
  OrdersViewModel({required this._repository}) {
    _repository.revision.addListener(_refetch);
  }

  final OrdersRepository _repository;

  OrdersData? _data;
  OrdersFilter _filter = OrdersFilter.all;
  bool _failed = false;
  bool _offline = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _repository.revision.removeListener(_refetch);
    super.dispose();
  }

  void _emit() {
    // async loads can finish after the view is gone (tab switched away)
    if (!_disposed) notifyListeners();
  }

  /// Null while the first load is in flight.
  OrdersData? get data => _data;

  /// True when the last load failed (view shows the error state).
  bool get failed => _failed;

  /// True when the last failure was a connection failure, so the screen
  /// shows the offline state instead of the generic error (tasks 5.21).
  bool get offline => _offline;

  /// Active filter chip.
  OrdersFilter get filter => _filter;

  /// The in-flight order, shown unless the Delivered filter is active.
  ActiveOrderSummary? get activeOrder {
    if (_filter == OrdersFilter.delivered) return null;
    return _data?.activeOrder;
  }

  /// Past orders, hidden while the Active filter is active.
  List<PastOrderSummary> get pastOrders {
    if (_filter == OrdersFilter.active) return const [];
    return _data?.pastOrders ?? const [];
  }

  /// First load. Called once by the view; later updates arrive via
  /// the repository's revision listenable.
  Future<void> load() async {
    if (_data != null) return;
    await _refetch();
  }

  Future<void> _refetch() async {
    try {
      _data = await _repository.fetchOrders();
      _failed = false;
    } catch (error) {
      _failed = true;
      _offline = isOfflineFailure(error);
    }
    _emit();
  }

  /// Pull to refresh: re-read the orders in place. Returns false when the
  /// read failed, so the view can say so once; a failure on a tab that
  /// already shows orders leaves them on screen.
  Future<bool> refresh() async {
    try {
      _data = await _repository.fetchOrders();
      _failed = false;
      _offline = false;
      _emit();
      return true;
    } catch (error) {
      if (_data == null) {
        _failed = true;
        _offline = isOfflineFailure(error);
        _emit();
      }
      return false;
    }
  }

  /// Error-state retry.
  Future<void> retry() async {
    _failed = false;
    _offline = false;
    _data = null;
    _emit();
    await load();
  }

  /// Filter chip selection.
  void selectFilter(OrdersFilter filter) {
    if (filter == _filter) return;
    _filter = filter;
    _emit();
  }
}
