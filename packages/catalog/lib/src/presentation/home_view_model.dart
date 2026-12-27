import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;
import 'package:location/location.dart';
import 'package:core/core.dart';
import 'package:orders/orders.dart';

import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/home_cache.dart';
import '../domain/home_data.dart';
import '../domain/vendor_kind.dart';
import '../domain/vendor.dart';
import 'home_extras.dart';

/// Home screen state. The view renders this and forwards events; no
/// business logic or navigation lives in the view.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required this._repository,
    this.cart,
    this.orders,
    this.addressLoader,
    this.addressPicker,
    this.addressPointLoader,
    this.cache,
    this.coverage = MapCoverage.northSinai,
  });

  final CatalogRepository _repository;

  /// The cart, for the header badge. Null leaves the count to the home data.
  final CartRepository? cart;

  /// The Orders tab's view model, shared with the tab and the dot: one read of
  /// the orders for the whole home. Null leaves both cards to the home data.
  final OrdersViewModel? orders;

  /// Whether the orders read has answered, so the view can reserve the hero's
  /// height instead of letting the cards push the list down when they land.
  bool get ordersRead => _extras.ordersRead;

  /// The badge and the two order cards. They are not in the home read - the
  /// cart and the orders are other modules' state - so they are read beside it
  /// and never in front of the first frame. See [HomeExtras].
  late final HomeExtras _extras = HomeExtras(
    cart: cart,
    orders: orders,
    onChanged: _emit,
  );

  /// The ground the app serves, the same box the map refuses to pin outside.
  ///
  /// A saved address outside it is a real address and the header says so, but
  /// no distance is measured from it: the fee and the ETA beside the number are
  /// not distance-based, and a card reading "25-35 min · 15 EGP · 320 km" is a
  /// number nobody can act on. The map already refuses to draw there, so the
  /// list refuses to measure there, from one box rather than two.
  final MapCoverage coverage;

  /// The customer's saved address line, read by the composition root (the
  /// catalog package has no address source of its own). Null when the build
  /// has none, and the header then falls back to whatever the home data
  /// carries.
  final Future<String?> Function()? addressLoader;

  String? _addressLine;

  /// The address line to show, when one was read; null leaves the header to
  /// the home data.
  String? get addressLine => _addressLine;

  /// Opens the customer's saved addresses and answers the line they picked,
  /// or null when they dismissed it. The composition root owns the sheet and
  /// the address book (catalog owns no address source); null on a build with
  /// no address book, and the header is then a plain label.
  final Future<String?> Function()? addressPicker;

  /// The customer's default address point, read by the composition root for the
  /// same reason the line is: the catalog package owns no address source. It is
  /// what the vendor map measures distances from, and null means the map shows
  /// none rather than measuring from zero.
  final Future<LocationFix?> Function()? addressPointLoader;

  /// Where the last read is kept, so a customer with no signal still sees the
  /// shops they saw this morning (idea 11). Null leaves the offline screen as
  /// it is today: an error and a retry.
  final HomeCache? cache;

  /// When the shops on screen were read, when they came from the cache. Null
  /// when they are this session's own read.
  DateTime? _staleAt;

  /// The moment the shops on screen were read, if they are not fresh.
  DateTime? get staleAt => _staleAt;

  /// True when the list is the phone's copy rather than a read that just
  /// landed. The screen says so, with its age, instead of pretending.
  bool get showingStale => _staleAt != null;

  /// The customer's own point once it has been read.
  LocationFix? _customerPoint;

  LocationFix? get customerPoint => _customerPoint;

  HomeData? _all;
  VendorKind? _selectedKind;

  /// Whether the home is showing the map instead of the vendor list. Both are
  /// the same vendors from the same read; this only says which one is on
  /// screen, so switching back does not lose the list's place.
  bool _showMap = false;

  /// Set the first time the map is opened, so its archive is not fetched for a
  /// customer who never taps the toggle.
  bool _mapOpened = false;

  bool get showMap => _showMap;

  /// Whether the map has ever been built. The list keeps its scroll position by
  /// staying mounted behind the map, and the map is only built once it is
  /// wanted.
  bool get mapOpened => _mapOpened;

  /// The header's toggle: list to map, or map back to the list.
  void toggleMap() {
    _showMap = !_showMap;
    if (_showMap) _mapOpened = true;
    _emit();
  }

  int _selectedTab = 0;

  bool _failed = false;
  bool _offline = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _extras.dispose();
    super.dispose();
  }

  void _emit() {
    // async loads can finish after the view is gone (tab switched away)
    if (!_disposed) notifyListeners();
  }

  /// The home to render: every vendor, or only the chosen kind's vendors.
  /// Null while the first load is in flight.
  HomeData? get data {
    final all = _all;
    if (all == null) return null;
    if (!_extras.hasValues) return all.filteredTo(_selectedKind);
    final merged = all.withExtras(
      cartItemCount: _extras.cartItemCount ?? all.cartItemCount,
      activeOrder: _extras.ordersRead ? _extras.activeOrder : all.activeOrder,
      lastOrder: _extras.ordersRead ? _extras.lastOrder : all.lastOrder,
    );
    return merged.filteredTo(_selectedKind);
  }

  List<Vendor> get searchVendors => _all?.vendors ?? const [];

  /// The browse row: the kinds the read says have a vendor open right now,
  /// in the backend's order. Read from the whole home, so choosing one never
  /// takes the other cards off the screen.
  List<VendorKind> get vendorKinds => _all?.vendorKinds ?? const [];

  /// The kind narrowing the list right now; null shows every vendor.
  VendorKind? get selectedKind => _selectedKind;

  /// A card tap narrows the list to that kind's vendors; tapping the card
  /// already in force clears the filter.
  void selectKind(VendorKind kind) {
    _selectedKind = _selectedKind?.code == kind.code ? null : kind;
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
    // the point travels with the address: both are the same row, and the map
    // cannot measure anything without it
    await _readPoint();
    if (_all != null) return;
    try {
      final home = await _readHome();
      final readAt = DateTime.now().toUtc();
      _all = home;
      _failed = false;
      _staleAt = null;
      await _loadAddress();
      // the cards are on screen before the cache write starts: a slow disk
      // must not hold up the first frame (home_offline_cache_test)
      _emit();
      await _keep(home, readAt);
    } catch (error) {
      _failed = true;
      _offline = isOfflineFailure(error);
      // a customer with no signal still gets the shops they saw this morning,
      // with their age on screen, instead of a wall that says nothing
      await _fallBackToCache();
      _emit();
    }
    // the vendors are on screen before any of this starts: the badge and the
    // order cards arrive a moment later rather than holding up the first frame
    unawaited(_extras.start());
  }

  /// Keeps this read for the next time the signal is gone. A phone that cannot
  /// write loses nothing it had: the customer still has the live screen.
  Future<void> _keep(HomeData home, DateTime readAt) async {
    final store = cache;
    if (store == null) return;
    try {
      await store.write(home, readAt, addressLine: _addressLine);
    } on Object {
      // a cache that cannot be written is not a home that failed
    }
  }

  /// The last read, when the live one failed. No cache means the screen keeps
  /// the error state it always had.
  Future<void> _fallBackToCache() async {
    final store = cache;
    if (store == null) return;
    try {
      final kept = await store.read();
      if (kept == null) return;
      _all = kept.data;
      _addressLine = kept.addressLine;
      _staleAt = kept.at;
      _failed = false;
    } on Object {
      // an unreadable cache is the same as no cache
    }
  }

  /// Ask the address book where the customer is now.
  ///
  /// The point is the row the address line comes from, so it moves when the
  /// address does: reading it once at first load left every card measuring from
  /// the place the customer had chosen at sign-up, while the header said the
  /// new one. A loader that fails or is missing means no point, which means no
  /// distance rather than a distance from somewhere nobody chose.
  Future<void> _readPoint() async {
    final point = addressPointLoader;
    if (point == null) {
      _customerPoint = null;
      return;
    }
    try {
      _customerPoint = await point();
    } on Object {
      _customerPoint = null;
    }
  }

  /// The home read, measured from the customer's own point when the address
  /// book gave one: every card then carries the same distance the map shows,
  /// from the same column. No point, no distance, and the card says nothing
  /// rather than measuring from a place nobody chose.
  Future<HomeData> _readHome() {
    final point = _customerPoint;
    final served =
        point != null &&
        coverage.covers(lat: point.latitude, lon: point.longitude);
    return _repository.fetchHome(
      nearLat: served ? point.latitude : null,
      nearLon: served ? point.longitude : null,
    );
  }

  /// Pull to refresh: re-read the home data in place, keeping what the
  /// customer already sees (no skeleton, no error screen). Returns false
  /// when the read failed, so the view can say so once; a failure on a
  /// screen that already has data leaves that data on screen.
  Future<bool> refresh() async {
    try {
      // the customer may have moved since the last read, so the point is asked
      // for again before anything is measured from it
      await _readPoint();
      final home = await _readHome();
      final readAt = DateTime.now().toUtc();
      _all = home;
      _failed = false;
      _offline = false;
      _staleAt = null;
      await _loadAddress();
      _emit();
      // a pull to refresh is a request for fresh cards too, not only fresh
      // vendors
      unawaited(_extras.refreshOrders());
      await _keep(home, readAt);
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

  /// The header was tapped: show the address the customer picked. A pick that
  /// was dismissed, or one that failed, leaves the address already on screen,
  /// because a half-finished change is not a reason to blank the header.
  Future<void> changeAddress() async {
    final pick = addressPicker;
    if (pick == null) return;
    try {
      final line = await pick();
      if (line == null) return;
      // the header answers at once: a pick the customer just made should not
      // wait on a read
      _addressLine = line;
      _emit();
      // the picker moves the app's default address, so the point moves with it
      // and every card has to be measured from the new one
      await _readPoint();
      _all = await _readHome();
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
