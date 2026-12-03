import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import 'orders_view_model.dart';
import 'widgets/active_order_card.dart';
import 'widgets/past_order_card.dart';

/// Orders tab body (wireframe 6-orders): title, All/Active/Delivered
/// filter chips, the in-flight order with Track, then past orders with
/// Order again. The bottom navigation shell lives in HomeScreen.
class OrdersBody extends StatefulWidget {
  const OrdersBody({super.key, this.viewModel});

  /// Test hook; null creates the default view model.
  final OrdersViewModel? viewModel;

  @override
  State<OrdersBody> createState() => _OrdersBodyState();
}

class _OrdersBodyState extends State<OrdersBody> {
  late final OrdersViewModel _vm = widget.viewModel ?? OrdersViewModel();

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final data = _vm.data;
        if (_vm.failed) {
          return AppErrorState(message: l10n.loadError, onRetry: _vm.retry);
        }
        if (data == null) {
          return const Center(child: AppLoader());
        }
        final filters = [
          (OrdersFilter.all, l10n.filterAll),
          (OrdersFilter.active, l10n.filterActive),
          (OrdersFilter.delivered, l10n.filterDelivered),
        ];
        final activeOrder = _vm.activeOrder;
        final pastOrders = _vm.pastOrders;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Text(
              l10n.ordersTitle,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: AppFontWeights.emphasis),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (final (filter, label) in filters) ...[
                  AppChip(
                    label: label,
                    selected: _vm.filter == filter,
                    onSelected: (_) => _vm.selectFilter(filter),
                  ),
                  if (filter != filters.last.$1)
                    const SizedBox(width: AppSpacing.sm),
                ],
              ],
            ),
            if (activeOrder != null) ...[
              const SizedBox(height: AppSpacing.md),
              ActiveOrderCard(order: activeOrder, showIcon: false),
            ],
            if (pastOrders.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.pastOrdersTitle,
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final order in pastOrders) ...[
                PastOrderCard(order: order),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ],
        );
      },
    );
  }
}
