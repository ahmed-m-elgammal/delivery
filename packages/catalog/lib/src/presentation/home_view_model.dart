import 'package:flutter/foundation.dart' hide Category;
import 'package:core/core.dart';

import '../domain/catalog_repository.dart';
import '../domain/home_category.dart';
import '../domain/home_data.dart';

/// Home screen state. The view renders this and forwards events; no
/// business logic or navigation lives in the view.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({required this._repository, this.addressLoader});

  final CatalogRepository _repository;

  /// The customer's saved address line, read by the composition root (the
  /// catalog package has no address source of its own). Null when the build
  /// has none, and the header then falls back to whatever the home data
  /// carries.
  final Future<String?> Function()? addressLoader;

  String? _addressLine;

  /// The address line to show, when one was read; null leaves the header to
  /// the home data.
  String? get addressLine => _addressLine;

  HomeData? _all;
  HomeCategory? _selectedCategory;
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

  /// The home to render: every vendor, or only the chosen tile's vendors.
  /// Null while the first load is in flight.
  HomeData? get data => _all?.filteredTo(_selectedCategory);

  /// The browse tiles, read from every vendor so choosing one never takes
  /// the other off the screen; a tile with nothing open under it is not
  /// drawn at all (Ali 84150019, points 2 and 4).
  List<HomeCategory> get browseTiles =>
      HomeCategory.tilesFor(_all?.vendors ?? const []);

  /// The tile narrowing the list right now; null shows every vendor.
  HomeCategory? get selectedCategory => _selectedCategory;

  /// A tile tap narrows the list to that tile's vendors; tapping the tile
  /// already in force clears the filter.
  void selectCategory(HomeCategory category) {
    _selectedCategory = _selectedCategory == category ? null : category;
    _emit();
  }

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
    if (_all != null) return;
    try {
      _all = await _repository.fetchHome();
      _failed = false;
      await _loadAddress();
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
      _all = await _repository.fetchHome();
      _failed = false;
      _offline = false;
      await _loadAddress();
      _emit();
      return true;
    } catch (error) {
      if (_all == null) {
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
    _all = null;
    _emit();
    await load();
  }

  /// Bottom navigation selection.
  void selectTab(int index) {
    if (index == _selectedTab) return;
    _selectedTab = index;
    _emit();
  }

  /// A missing address never fails the home: the header simply stays as the
  /// home data left it.
  Future<void> _loadAddress() async {
    final loader = addressLoader;
    if (loader == null) return;
    try {
      _addressLine = await loader();
    } on Object {
      // an address read that fails is not a home that fails
      _addressLine = null;
    }
  }
}
