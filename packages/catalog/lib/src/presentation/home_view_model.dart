import 'package:flutter/foundation.dart' hide Category;
import 'package:core/core.dart';

import '../domain/catalog_repository.dart';
import '../domain/home_data.dart';

/// Home screen state. The view renders this and forwards events; no
/// business logic or navigation lives in the view.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required this._repository,
    this.addressLoader,
    this.addressPicker,
  });

  final CatalogRepository _repository;

  /// The customer's saved address line, read by the composition root (the
  /// catalog package has no address source of its own). Null when the build
  /// has none, and the header then falls back to whatever the home data
  /// carries.
  final Future<String?> Function()? addressLoader;

  /// Opens the customer's saved addresses and answers the line they picked,
  /// or null when they dismissed it. The composition root owns the sheet and
  /// the address book (catalog owns no address source); null on a build with
  /// no address book, and the header is then a plain label.
  final Future<String?> Function()? addressPicker;

  String? _addressLine;

  /// The address line to show, when one was read; null leaves the header to
  /// the home data.
  String? get addressLine => _addressLine;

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
      _data = await _repository.fetchHome();
      _failed = false;
      _offline = false;
      await _loadAddress();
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

  /// The header was tapped: show the address the customer picked. A pick that
  /// was dismissed, or one that failed, leaves the address already on screen,
  /// because a half-finished change is not a reason to blank the header.
  Future<void> changeAddress() async {
    final pick = addressPicker;
    if (pick == null) return;
    try {
      final line = await pick();
      if (line == null) return;
      _addressLine = line;
      _emit();
    } on Object {
      // the picker failing is not the home failing: keep what it shows
    }
  }

  /// True when the header can open a picker.
  bool get canChangeAddress => addressPicker != null;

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
