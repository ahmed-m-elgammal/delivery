import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../domain/dish_hit.dart';
import '../domain/dish_hit_group.dart';
import '../domain/dish_search_repository.dart';
import '../domain/recent_searches.dart';
import '../domain/search_category.dart';
import '../domain/vendor.dart';

/// Search state: the typed text, the open now switch and the results.
/// Typing waits a moment before it asks, and an answer to an older query
/// never replaces a newer one.
class SearchViewModel extends ChangeNotifier {
  SearchViewModel({
    required this.repository,
    this.vendors = const [],
    this.delay = AppDuration.medium,
    this.recent,
  });

  final DishSearchRepository repository;
  final Duration delay;
  final List<Vendor> vendors;

  /// Where the last few searches are kept, when the build has somewhere to keep
  /// them (idea 10). Null leaves the search screen without the block: a build
  /// with no store shows nothing rather than pretending to remember.
  final RecentSearches? recent;

  List<String> _recentSearches = const [];

  /// The last few words the customer searched, newest first, and only the ones
  /// a search actually ran for.
  List<String> get recentSearches => _recentSearches;

  String _query = '';
  String? _selectedCategory;
  final _categories = <(String, bool), List<SearchCategory>>{};
  bool _openOnly = false;
  List<DishHit> _results = const [];
  List<DishHitGroup> _groups = const [];
  bool _loading = false;
  bool _failed = false;
  int _ticket = 0;
  Timer? _timer;
  bool _disposed = false;

  String get query => _query;
  bool get openOnly => _openOnly;
  List<DishHit> get results => _results;

  /// The same results, one entry per vendor: the vendor's open or closed state
  /// is the vendor's, so it is printed once above its dishes (field study,
  /// Dec 2026) and a closed vendor's dishes are shown, not offered.
  List<DishHitGroup> get groups => _groups;
  bool get loading => _loading;
  bool get failed => _failed;

  /// Fewer than two letters is the prompt state: nothing is asked.
  bool get hasQuery => _query.trim().length >= 2;

  String? get selectedCategory => _selectedCategory;

  List<SearchCategory> categories(String languageCode) => hasQuery || _loading
      ? const []
      : _categories.putIfAbsent(
          (languageCode, _openOnly),
          () => SearchCategory.fromVendors(
            vendors,
            languageCode,
            openOnly: _openOnly,
          ),
        );

  void toggleCategory(String key) {
    _selectedCategory = _selectedCategory == key ? null : key;
    _emit();
  }

  void setQuery(String text) {
    _selectedCategory = null;
    _query = text;
    _schedule();
  }

  void setOpenOnly(bool value) {
    if (_openOnly == value) return;
    _openOnly = value;
    _selectedCategory = null;
    _schedule(immediately: true);
  }

  void retry() => _schedule(immediately: true);

  /// Reads the words kept on this phone. Called once by the screen.
  Future<void> loadRecent() async {
    final store = recent;
    if (store == null) return;
    try {
      _recentSearches = await store.load();
    } on Object {
      // a list of words that cannot be read is not a search that failed
      _recentSearches = const [];
    }
    _emit();
  }

  /// Runs one of the kept words again, as if it had just been typed.
  void useRecent(String word) {
    _selectedCategory = null;
    _query = word.trim();
    _schedule(immediately: true);
  }

  /// Forgets every kept word.
  Future<void> clearRecent() async {
    final store = recent;
    if (store == null) return;
    _recentSearches = const [];
    _emit();
    try {
      await store.clear();
    } on Object {
      // nothing to tell the customer: the block is already gone
    }
  }

  /// Keeps the word a search just ran for. Called from the run itself, so a
  /// letter typed and paused on is not a search; the store folds a word the
  /// customer is still typing into the one it started as.
  Future<void> _remember(String word) async {
    final store = recent;
    if (store == null) return;
    try {
      _recentSearches = await store.record(word);
      _emit();
    } on Object {
      // remembering is a convenience; a phone that cannot write loses nothing
    }
  }

  void _schedule({bool immediately = false}) {
    _timer?.cancel();
    _ticket++;
    _failed = false;
    if (!hasQuery) {
      _results = const [];
      _groups = const [];
      _loading = false;
      _emit();
      return;
    }
    _loading = true;
    _emit();
    final ticket = _ticket;
    _timer = Timer(immediately ? Duration.zero : delay, () => _run(ticket));
  }

  Future<void> _run(int ticket) async {
    try {
      final hits = await repository.search(_query, openOnly: _openOnly);
      if (ticket != _ticket) return;
      _results = hits;
      _groups = groupDishHits(hits);
      _remember(_query);
    } on Object {
      if (ticket != _ticket) return;
      _results = const [];
      _groups = const [];
      _failed = true;
    }
    _loading = false;
    _emit();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
