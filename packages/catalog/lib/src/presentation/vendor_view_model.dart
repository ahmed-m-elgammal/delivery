import 'package:flutter/foundation.dart' hide Category;
import 'package:core/core.dart';

import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/menu_section_group.dart';
import '../domain/product.dart';
import '../domain/vendor_page_data.dart';
import '../domain/vendor_page_read_failure.dart';

/// Whether the error screen names the failure instead of only apologising.
/// A build-time switch, because the sentence a customer should read and the
/// sentence a person diagnosing the app needs are not the same one: the test
/// APKs carry `--dart-define=SHOW_LOAD_DETAILS=true` so a screenshot from a
/// phone says which read failed and how, and a shipped build leaves it off.
const showLoadDetails = bool.fromEnvironment('SHOW_LOAD_DETAILS');

/// Vendor page state, including the in-progress fixture cart: the add
/// button updates the bottom bar for real. The view renders this and
/// forwards events; no business logic or navigation lives in the view.
class VendorViewModel extends ChangeNotifier {
  VendorViewModel({
    required this.vendorId,
    required this._repository,
    required this._cartRepository,
  });

  final String vendorId;
  final CatalogRepository _repository;
  final CartRepository _cartRepository;

  VendorPageData? _data;
  String? _selectedSectionId;
  List<Product> _products = const [];
  List<MenuSectionGroup> _groups = const [];
  List<MenuSection> _sections = const [];

  /// How many rows each section holds, and how many the list will draw.
  /// Recomputed whenever the page re-filters: on load, on a refresh and on
  /// every chip tap, never on a build.
  Map<String, int> _sectionCounts = const {};
  int _productCount = 0;
  bool _failed = false;
  bool _offline = false;

  /// The failure behind the error state, kept rather than dropped: without it
  /// the screen can only repeat one sentence for every cause, which is what
  /// made the 27 Dec shop-page fault unreadable from the outside.
  Object? _error;
  bool _disposed = false;

  /// The cart the page writes to; the expanded item block adds its lines here.
  CartRepository get cartRepository => _cartRepository;

  /// Live cart summary from the injected cart repository (A11); a
  /// narrow listenable: only the badge and cart bar rebuild on add.
  ValueListenable<CartSnapshot> get cart => _cartRepository.cart;

  /// Live cart lines, so each menu row can show how many of its product are
  /// already in the cart. Same underlying state as [cart].
  ValueListenable<List<CartVendorPart>> get parts => _cartRepository.parts;

  /// How many of [productId] the cart holds right now.
  int quantityOf(List<CartVendorPart> cartParts, String productId) {
    for (final part in cartParts) {
      for (final line in part.lines) {
        if (line.product.id == productId) return line.quantity;
      }
    }
    return 0;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    // async loads can finish after the view is gone (back pressed)
    if (!_disposed) notifyListeners();
  }

  /// Null while the first load is in flight.
  VendorPageData? get data => _data;

  /// True when the last load failed (view shows the error state).
  bool get failed => _failed;

  /// The error behind [failed], or null.
  Object? get error => _error;

  /// A short line under the error, naming what failed and how - only when the
  /// build asked for it (see [showLoadDetails]).
  String? get errorDetail {
    final error = _error;
    if (!showLoadDetails || error == null) return null;
    final read = error is VendorPageReadFailure ? error.read : 'page';
    final cause = error is VendorPageReadFailure ? error.cause : error;
    // the read, the exception's own type, and what it said - a Postgrest
    // exception carries its code and message in that text, so a screenshot
    // names the failing call and why it failed without anyone guessing
    final said = cause.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    final short = said.length > 150 ? '${said.substring(0, 150)}...' : said;
    return '$read read - ${cause.runtimeType}: $short';
  }

  /// True when the last failure was a connection failure, so the screen
  /// shows the offline state instead of the generic error (tasks 5.21).
  bool get offline => _offline;

  /// Active menu section; null is the synthetic All tab.
  String? get selectedSectionId => _selectedSectionId;

  /// Products after the active section filter. Cached: recomputed on
  /// load and section change only, never per build (perf audit 4).
  List<Product> get products => _products;

  /// Sections with their products, grouped here so the view only
  /// renders (MVVM audit A2). Empty sections drop out.
  List<MenuSectionGroup> get groups => _groups;

  /// Whether the list has a row to draw. The rows are the products inside the
  /// groups, not the groups and not the products on their own: a menu whose
  /// every row is uncategorised has products and no groups, and a chosen
  /// section with nothing in it has a group and no rows. Both draw nothing, and
  /// the screen must say so rather than show a bare page.
  bool get hasRows => _groups.any((group) => group.products.isNotEmpty);

  /// The sections the page can show, in menu order: a section whose products
  /// are all hidden (weight items, an item with no variants) would be a chip
  /// that opens an empty page, so it is left out (gap list 1.1).
  List<MenuSection> get sections => _sections;

  /// The number each section chip prints, by section id (26 Dec 2026: a chip
  /// says how much is behind it). A section with nothing in it is already left
  /// out of [sections], so every chip has a count.
  Map<String, int> get sectionCounts => _sectionCounts;

  /// What the All chip prints: the rows the list will draw, which is the sum
  /// over the sections it shows - not every product in the read. An item with
  /// no category belongs to no section, is drawn nowhere, and must not be
  /// counted here; a number that disagrees with the rows below it is worse than
  /// no number at all.
  int get productCount => _productCount;

  void _refilter() {
    final data = _data;
    var id = _selectedSectionId;
    if (data == null) {
      _products = const [];
      _groups = const [];
      _sections = const [];
      _sectionCounts = const {};
      _productCount = 0;
      return;
    }
    // counts are the whole menu's, not the chosen section's: a chip's number
    // must not change because another chip is selected
    final counts = <String, int>{};
    for (final product in data.products) {
      counts.update(product.sectionId, (count) => count + 1, ifAbsent: () => 1);
    }
    _sectionCounts = counts;
    _sections = [
      for (final section in data.sections)
        if (data.products.any((p) => p.sectionId == section.id)) section,
    ];
    // the rows the list draws: exactly the sections it shows, summed. A row in
    // no section is drawn nowhere, so it is not counted (0032 leaves an item's
    // category null when its proposal names none, so this is reachable).
    _productCount = _sections.fold(0, (sum, s) => sum + (counts[s.id] ?? 0));
    // a refresh can empty the section the customer is looking at
    if (id != null && !_sections.any((s) => s.id == id)) {
      _selectedSectionId = null;
      id = null;
    }
    _products = id == null
        ? data.products
        : data.products.where((p) => p.sectionId == id).toList();
    _groups = [
      for (final section in data.sections)
        if (id == null || section.id == id)
          if (_products.any((p) => p.sectionId == section.id))
            MenuSectionGroup(
              section: section,
              products: _products
                  .where((p) => p.sectionId == section.id)
                  .toList(),
            ),
    ];
  }

  /// First load. Called once by the view.
  Future<void> load() async {
    if (_data != null) return;
    try {
      _data = await _repository.fetchVendor(vendorId);
      _failed = false;
      _error = null;
      _refilter();
    } catch (error) {
      _failed = true;
      _error = error;
      _offline = isOfflineFailure(error);
    }
    _emit();
  }

  /// Error-state retry.
  Future<void> retry() async {
    _failed = false;
    _offline = false;
    _error = null;
    _data = null;
    _emit();
    await load();
  }

  /// Pull to refresh: re-reads the vendor and its menu without dropping the
  /// page to the skeleton, keeping the customer's section choice.
  Future<void> refresh() async {
    try {
      _data = await _repository.fetchVendor(vendorId);
      _failed = false;
      _offline = false;
      _error = null;
      _refilter();
    } catch (error) {
      // keep what is on screen; a failed pull only flips the flags
      _failed = _data == null;
      _offline = isOfflineFailure(error);
    }
    _emit();
  }

  /// Menu section chip selection; null selects All.
  void selectSection(String? sectionId) {
    if (sectionId == _selectedSectionId) return;
    _selectedSectionId = sectionId;
    _refilter();
    _emit();
  }

  /// Adds a product to the cart; only the badge and cart bar rebuild
  /// (the page body is not notified).
  void addToCart(Product product) {
    final vendor = _data?.vendor;
    if (product.soldOut || vendor == null) return;
    _cartRepository.addItem(vendor, product);
  }

  /// Sets how many of [product] the cart holds; 0 removes the line.
  void setQuantity(Product product, int quantity) {
    _cartRepository.setQuantity(vendorId, product.id, quantity);
  }
}
