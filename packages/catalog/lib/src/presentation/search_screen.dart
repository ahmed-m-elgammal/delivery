import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/cart_repository.dart';
import '../domain/dish_hit.dart';
import '../domain/dish_hit_group.dart';
import '../domain/dish_search_repository.dart';
import '../domain/recent_searches.dart';
import '../domain/search_category.dart';
import '../domain/vendor.dart';
import 'search_view_model.dart';
import 'widgets/dish_hit_tile.dart';
import 'widgets/search_vendor_header.dart';
import 'widgets/vendor_card.dart';

/// Dish search (Ali 60936075): type a dish or a vendor name in English or
/// Arabic, see dish, price, vendor and open or closed, tap to open that
/// vendor's menu. The shell decides what opening a vendor means.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    required this.repository,
    required this.onOpenVendor,
    this.vendors = const [],
    this.cart,
    this.onViewCart,
    this.viewModel,
    this.recent,
    super.key,
  });

  final DishSearchRepository repository;
  final void Function(String vendorId) onOpenVendor;

  /// The loaded catalogue that fed Home, before any Home category filter.
  final List<Vendor> vendors;
  final ValueListenable<CartSnapshot>? cart;
  final VoidCallback? onViewCart;

  /// Test hook; null creates the default view model.
  final SearchViewModel? viewModel;

  /// Where the last few searches are kept (idea 10). Null leaves the block out,
  /// which is what a build with nowhere to keep them should show.
  final RecentSearches? recent;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final SearchViewModel _vm =
      widget.viewModel ??
      SearchViewModel(
        repository: widget.repository,
        vendors: widget.vendors,
        recent: widget.recent,
      );
  late final _queryField = TextEditingController(text: _vm.query);
  final _queryFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _vm.loadRecent();
  }

  @override
  void dispose() {
    _queryField.dispose();
    _queryFocus.dispose();
    if (widget.viewModel == null) _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppAppBar(
        title: l10n.searchTitle,
        actions: [
          if (widget.onViewCart != null)
            AppCartButton.listening(
              source: widget.cart,
              countOf: (snapshot) => snapshot.itemCount,
              onTap: widget.onViewCart,
              tooltip: l10n.viewCart,
              foreground: AppColors.textPrimary,
              iconSize: AppIconSize.headerAction,
            ),
        ],
      ),
      body: AppContentWidth(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ListenableBuilder(
            listenable: _vm,
            builder: (context, _) {
              final categories = _vm.categories(language);
              final selected = categories.indexWhere(
                (category) => category.key == _vm.selectedCategory,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppTextField(
                    label: l10n.searchDishesHint,
                    controller: _queryField,
                    focusNode: _queryFocus,
                    onChanged: _vm.setQuery,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (_vm.recentSearches.isNotEmpty &&
                      !_vm.hasQuery &&
                      !_vm.loading) ...[
                    _recent(l10n),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppChip(
                    label: l10n.searchOpenNow,
                    selected: _vm.openOnly,
                    onSelected: _vm.setOpenOnly,
                  ),
                  if (categories.isNotEmpty)
                    AppChipRow(
                      labels: [
                        for (final category in categories) category.label,
                      ],
                      selectedIndex: selected < 0 ? null : selected,
                      onSelected: (index) {
                        _queryFocus.unfocus();
                        if (_queryField.text.isNotEmpty) {
                          _queryField.clear();
                          _vm.setQuery('');
                        }
                        _vm.toggleCategory(categories[index].key);
                      },
                    ),
                  const SizedBox(height: AppSpacing.md),
                  Expanded(
                    child: _body(
                      l10n,
                      selected < 0 ? null : categories[selected],
                      hasCategories: categories.isNotEmpty,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// The last few words this phone remembers (idea 10): one tap to run one
  /// again, and a Clear that forgets them. Shown only while the field is empty,
  /// because a customer reading results is not choosing a word.
  Widget _recent(CatalogLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              l10n.searchRecentTitle,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          AppButton(
            kind: AppButtonKind.text,
            label: l10n.searchRecentClear,
            onPressed: _vm.clearRecent,
          ),
        ],
      ),
      AppChipRow(
        labels: _vm.recentSearches,
        onSelected: (index) {
          final word = _vm.recentSearches[index];
          _queryField.text = word;
          _queryFocus.unfocus();
          _vm.useRecent(word);
        },
      ),
    ],
  );

  Widget _body(
    CatalogLocalizations l10n,
    SearchCategory? category, {
    required bool hasCategories,
  }) {
    if (_vm.loading && _vm.results.isEmpty) {
      return const Center(child: AppSpinner());
    }
    if (_vm.failed) {
      return AppErrorState(
        message: l10n.searchErrorTitle,
        detail: l10n.searchErrorMessage,
        retryLabel: l10n.searchRetry,
        onRetry: _vm.retry,
      );
    }
    if (category != null) return _categoryResults(category);
    if (!_vm.hasQuery || _vm.results.isEmpty) {
      final noMatches = _vm.hasQuery;
      return AppEmptyState(
        icon: Icons.search_rounded,
        title: noMatches ? l10n.searchNoResultsTitle : l10n.searchPromptTitle,
        message: noMatches
            ? l10n.searchNoResultsMessage
            : hasCategories
            ? l10n.searchPromptMessage
            : l10n.searchPromptWithoutCategories,
        actionLabel: noMatches ? l10n.searchAgain : l10n.searchTypeAction,
        primaryAction: true,
        onAction: () {
          if (noMatches) {
            _queryField.clear();
            _vm.setQuery('');
          }
          _queryFocus.requestFocus();
        },
      );
    }
    return _results(_vm.groups);
  }

  Widget _categoryResults(SearchCategory category) => ListView.builder(
    key: ValueKey(category.key),
    padding: EdgeInsets.zero,
    itemCount: category.vendors.length,
    itemBuilder: (_, index) {
      final vendor = category.vendors[index];
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: VendorCard(
          vendor: vendor,
          onTap: () => widget.onOpenVendor(vendor.id),
        ),
      );
    },
  );

  /// The results by vendor: one header per vendor with its state, then its
  /// dishes. A dish at a closed vendor stays visible and cannot be opened.
  ///
  /// Built lazily over a flattened list of rows (a header, then its dishes):
  /// the screen rebuilds on every keystroke, and an eager ListView would build
  /// every tile - and, the day the search row carries a photo, ask for every
  /// off-screen image - on each one.
  Widget _results(List<DishHitGroup> groups) {
    final rows = <_SearchRow>[
      for (final group in groups) ...[
        _SearchRow.header(group),
        for (final hit in group.hits) _SearchRow.hit(group, hit),
      ],
    ];
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: rows.length,
      itemBuilder: (_, i) {
        final row = rows[i];
        final group = row.group;
        final hit = row.hit;
        if (hit == null) return SearchVendorHeader(group: group);
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: DishHitTile(
            hit: hit,
            onTap: group.isOpen
                ? () => widget.onOpenVendor(group.vendorId)
                : null,
          ),
        );
      },
    );
  }
}

/// One line of the result list: a vendor's header, or one of its dishes.
class _SearchRow {
  const _SearchRow._(this.group, this.hit);

  factory _SearchRow.header(DishHitGroup group) => _SearchRow._(group, null);
  factory _SearchRow.hit(DishHitGroup group, DishHit hit) =>
      _SearchRow._(group, hit);

  final DishHitGroup group;

  /// Null on a header row.
  final DishHit? hit;
}
