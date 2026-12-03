import 'package:flutter/foundation.dart' hide Category;

import '../domain/order_tracking.dart';
import '../domain/orders_repository.dart';

/// Order tracking screen state (tasks 5.12). The view renders this and
/// forwards events; no business logic or navigation lives in the view.
class OrderTrackingViewModel extends ChangeNotifier {
  OrderTrackingViewModel({required this._repository}) {
    _repository.revision.addListener(_refetch);
  }

  final OrdersRepository _repository;

  OrderTrackingDetail? _detail;
  bool _failed = false;
  bool _disposed = false;
  int _selectedPart = 0;

  @override
  void dispose() {
    _disposed = true;
    _repository.revision.removeListener(_refetch);
    super.dispose();
  }

  void _emit() {
    // async loads can finish after the view is gone (back pressed)
    if (!_disposed) notifyListeners();
  }

  /// Null while the first load is in flight.
  OrderTrackingDetail? get detail => _detail;

  /// True when the last load failed (view shows the error state).
  bool get failed => _failed;

  /// Selected vendor tab (wireframe 4-tracking: one tab per vendor
  /// part when there is more than one).
  int get selectedPart => _selectedPart;

  /// First load. Called once by the view; status updates arrive via
  /// the repository's revision listenable (Realtime later, 52847765).
  Future<void> load() async {
    if (_detail != null) return;
    await _refetch();
  }

  Future<void> _refetch() async {
    try {
      _detail = await _repository.fetchActiveOrderTracking();
      _failed = false;
      final partCount = _detail?.parts.length ?? 0;
      if (_selectedPart >= partCount) _selectedPart = 0;
    } catch (_) {
      _failed = true;
    }
    _emit();
  }

  /// Error-state retry.
  Future<void> retry() async {
    _failed = false;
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
}
