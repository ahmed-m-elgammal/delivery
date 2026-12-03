import 'package:flutter/foundation.dart' hide Category;

import '../data/fake_catalog_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/category.dart';
import '../domain/home_data.dart';
import '../domain/vendor.dart';

/// Home screen state. The view renders this and forwards events; no
/// business logic or navigation lives in the view.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({CatalogRepository? repository})
      : _repository = repository ?? const FakeCatalogRepository();

  final CatalogRepository _repository;

  HomeData? _data;
  String? _selectedCategoryId;
  int _selectedTab = 0;
  bool _failed = false;

  /// Null while the first load is in flight.
  HomeData? get data => _data;

  /// True when the last load failed (view shows the error state).
  bool get failed => _failed;

  /// Bottom navigation selection (0 = home).
  int get selectedTab => _selectedTab;

  /// Active category filter; null means all.
  String? get selectedCategoryId => _selectedCategoryId;

  List<Category> get categories => _data?.categories ?? const [];

  /// Vendors after the active category filter.
  List<Vendor> get vendors {
    final all = _data?.vendors ?? const <Vendor>[];
    final id = _selectedCategoryId;
    if (id == null) return all;
    return all.where((v) => v.categoryId == id).toList();
  }

  /// First load. Called once by the view.
  Future<void> load() async {
    if (_data != null) return;
    try {
      _data = await _repository.fetchHome();
      _failed = false;
    } catch (_) {
      _failed = true;
    }
    notifyListeners();
  }

  /// Re-apply after a failure.
  Future<void> retry() async {
    _data = null;
    _failed = false;
    notifyListeners();
    await load();
  }

  /// Toggles the category filter; tapping the active one clears it.
  void selectCategory(String id) {
    _selectedCategoryId = _selectedCategoryId == id ? null : id;
    notifyListeners();
  }

  void selectTab(int index) {
    _selectedTab = index;
    notifyListeners();
  }
}
