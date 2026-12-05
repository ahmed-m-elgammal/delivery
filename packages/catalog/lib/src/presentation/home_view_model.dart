import 'package:flutter/foundation.dart' hide Category;
import 'package:core/core.dart';

import '../domain/catalog_repository.dart';
import '../domain/home_data.dart';

/// Home screen state. The view renders this and forwards events; no
/// business logic or navigation lives in the view.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({required this._repository});

  final CatalogRepository _repository;

  HomeData? _data;
  int _selectedTab = 0;
  bool _failed = false;
  bool _offline = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    // async loads can finish after the view is gone (tab switched away)
    if (!_disposed) notifyListeners();
  }

  /// Null while the first load is in flight.
  HomeData? get data => _data;

  /// True when the last load failed (view shows the error state).
  bool get failed => _failed;

  /// True when the last failure was a connection failure, so the screen
  /// shows the offline state instead of the generic error (tasks 5.21).
  bool get offline => _offline;

  /// Bottom navigation selection (0 = home; wireframe 1-home has three
  /// tabs: home, orders, profile).
  int get selectedTab => _selectedTab;

  /// First load. Called once by the view.
  Future<void> load() async {
    if (_data != null) return;
    try {
      _data = await _repository.fetchHome();
      _failed = false;
    } catch (error) {
      _failed = true;
      _offline = isOfflineFailure(error);
    }
    _emit();
  }

  /// Pull to refresh: re-read the home data in place, keeping what the
  /// customer already sees (no skeleton, no error screen). Returns false
  /// when the read failed, so the view can say so once; a failure on a
  /// screen that already has data leaves that data on screen.
  Future<bool> refresh() async {
    try {
      _data = await _repository.fetchHome();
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

  /// Bottom navigation selection.
  void selectTab(int index) {
    if (index == _selectedTab) return;
    _selectedTab = index;
    _emit();
  }
}
