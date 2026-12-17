import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/orders_localizations.dart';
import '../domain/order.dart';
import '../domain/orders_repository.dart';
import 'orders_view_model.dart';
import 'widgets/active_order_card.dart';
import 'widgets/orders_skeleton.dart';
import 'widgets/past_order_card.dart';

/// Orders tab body (wireframe 6-orders): title, All/Active/Delivered
/// filter chips, the in-flight order with Track, then past orders with
/// Order again. The bottom navigation shell lives in HomeScreen.
class OrdersBody extends StatefulWidget {
  const OrdersBody({
    super.key,
    this.repository,
    this.viewModel,
    this.onBrowse,
    this.isGuest = false,
    this.onSignIn,
    this.onTrack,
    this.onOrderAgain,
  }) : assert(
         repository != null || viewModel != null,
         'pass a repository, or a view model in tests',
       );

  /// Data source; the shell injects it (perf audit 6).
  final OrdersRepository? repository;

  /// Test hook; null creates the default view model.
  final OrdersViewModel? viewModel;

  /// Empty-state action: route to browsing (the shell switches to the
  /// home tab). Ali 52390653: empty states carry a useful action.
  final VoidCallback? onBrowse;

  /// Guest session (Ali 52467270): no orders fetch, just the sign-in
  /// prompt state.
  final bool isGuest;

  /// Order again on a past order; the shell owns the cart and the
  /// navigation.
  final void Function(PastOrderSummary order)? onOrderAgain;

  /// Sign-in prompt action; the composition root routes to login.
  final VoidCallback? onSignIn;

  /// Track action on the in-flight order card; the shell pushes the
  /// tracking screen (tasks 5.12).
  final VoidCallback? onTrack;

  @override
  State<OrdersBody> createState() => _OrdersBodyState();
}

class _OrdersBodyState extends State<OrdersBody> {
  late final OrdersViewModel _vm =
      widget.viewModel ?? OrdersViewModel(repository: widget.repository!);

  /// Dispose only a self-created view model, never an injected one.
  late final bool _ownsVm = widget.viewModel == null;

  @override
  void initState() {
    super.initState();
    // Guests never fetch orders; they get the sign-in prompt.
    if (!widget.isGuest) _vm.load();
  }

  @override
  void dispose() {
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    if (widget.isGuest) {
      return AppEmptyState(
        title: l10n.guestOrdersTitle,
        message: l10n.guestOrdersMessage,
        actionLabel: l10n.signIn,
        onAction: widget.onSignIn,
      );
    }
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        if (_vm.failed) {
          return AppErrorState(
            message: _vm.offline ? l10n.offlineError : l10n.loadError,
            art: _vm.offline ? AppStateArt.offline : AppStateArt.error,
            retryLabel: l10n.retry,
            onRetry: _vm.retry,
          );
        }
        return AppSkeletonGate(
          loading: _vm.waitingForContent,
          skeleton: const OrdersSkeleton(),
          builder: (context) => _loaded(context, l10n),
        );
      },
    );
  }

  Widget _loaded(BuildContext context, OrdersLocalizations l10n) {
    final filters = [
      (OrdersFilter.all, l10n.filterAll),
      (OrdersFilter.active, l10n.filterActive),
      (OrdersFilter.delivered, l10n.filterDelivered),
    ];
    final activeOrder = _vm.activeOrder;
    final pastOrders = _vm.pastOrders;
    if (_vm.isEmpty) {
      return AppEmptyState(
        icon: Icons.receipt_long_outlined,
        title: l10n.emptyOrdersTitle,
        message: l10n.emptyOrdersMessage,
        actionLabel: l10n.emptyOrdersAction,
        onAction: widget.onBrowse,
        primaryAction: true,
      );
    }
    // capped centered column on tablets (Ali 52780749)
    return AppContentWidth(
      child: AppRefreshIndicator(
        onRefresh: () => _refresh(context, l10n),
        child: ListView(
          // a short list must still accept the pull
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Text(
              l10n.ordersTitle,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: AppFontWeights.emphasis),
            ),
            const SizedBox(height: AppSpacing.md),
            AppChipRow(
              labels: [for (final (_, label) in filters) label],
              selectedIndex: filters.indexWhere(
                (entry) => entry.$1 == _vm.filter,
              ),
              onSelected: (index) => _vm.selectFilter(filters[index].$1),
            ),
            if (_vm.noFilterMatches)
              AppEmptyState(
                icon: Icons.receipt_long_outlined,
                title: l10n.filteredEmptyTitle,
                message: l10n.filteredEmptyMessage,
                actionLabel: l10n.filteredEmptyAction,
                onAction: () => _vm.selectFilter(OrdersFilter.all),
                primaryAction: true,
              ),
            if (activeOrder != null) ...[
              const SizedBox(height: AppSpacing.md),
              ActiveOrderCard(
                order: activeOrder,
                showIcon: false,
                onTrack: widget.onTrack,
              ),
            ],
            if (pastOrders.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.pastOrdersTitle,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final order in pastOrders) ...[
                PastOrderCard(order: order, onOrderAgain: widget.onOrderAgain),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// Pull to refresh: re-read the orders in place, and say so once when the
  /// read failed instead of leaving the customer guessing.
  Future<void> _refresh(BuildContext context, OrdersLocalizations l10n) async {
    final refreshed = await _vm.refresh();
    if (!refreshed && context.mounted) {
      AppSnackBar.show(context, l10n.loadError, isError: true);
    }
  }
}
