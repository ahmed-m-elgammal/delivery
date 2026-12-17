import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/dish_hit.dart';
import '../domain/dish_hit_group.dart';
import '../domain/dish_search_repository.dart';
import 'search_view_model.dart';
import 'widgets/dish_hit_tile.dart';
import 'widgets/search_vendor_header.dart';

/// Dish search (Ali 60936075): type a dish or a vendor name in English or
/// Arabic, see dish, price, vendor and open or closed, tap to open that
/// vendor's menu. The shell decides what opening a vendor means.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    required this.repository,
    required this.onOpenVendor,
    this.viewModel,
    super.key,
  });

  final DishSearchRepository repository;
  final void Function(String vendorId) onOpenVendor;

  /// Test hook; null creates the default view model.
  final SearchViewModel? viewModel;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final SearchViewModel _vm =
      widget.viewModel ?? SearchViewModel(repository: widget.repository);

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.searchTitle)),
      body: AppContentWidth(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ListenableBuilder(
            listenable: _vm,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextField(
                  label: l10n.searchDishesHint,
                  onChanged: _vm.setQuery,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppChip(
                  label: l10n.searchOpenNow,
                  selected: _vm.openOnly,
                  onSelected: _vm.setOpenOnly,
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(child: _body(l10n)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(CatalogLocalizations l10n) {
    if (!_vm.hasQuery) {
      return AppEmptyState(
        title: l10n.searchPromptTitle,
        message: l10n.searchPromptMessage,
      );
    }
    if (_vm.failed) {
      return AppEmptyState(
        title: l10n.searchErrorTitle,
        art: AppStateArt.error,
        message: l10n.searchErrorMessage,
        actionLabel: l10n.searchRetry,
        onAction: _vm.retry,
      );
    }
    if (_vm.loading && _vm.results.isEmpty) {
      return const Center(child: AppSpinner());
    }
    if (_vm.results.isEmpty) {
      return AppEmptyState(
        title: l10n.searchNoResultsTitle,
        message: l10n.searchNoResultsMessage,
      );
    }
    return _results(_vm.groups);
  }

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
