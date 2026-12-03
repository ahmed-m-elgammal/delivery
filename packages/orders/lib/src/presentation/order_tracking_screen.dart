import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/orders_localizations.dart';
import '../domain/orders_repository.dart';
import 'order_labels.dart';
import 'order_tracking_view_model.dart';
import 'widgets/part_timeline.dart';
import 'widgets/tracking_part_card.dart';

/// Order tracking screen (wireframe 4-tracking, tasks 5.12): big
/// status line, meta, ETA, one card per vendor part with its status
/// pill, per-vendor tabs, and the step timeline. Help is always
/// reachable (tasks 5.13): the app-bar Help pill and the WhatsApp
/// button render disabled until the support channel is wired (A14).
class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({
    required this.repository,
    this.viewModel,
    super.key,
  });

  /// The orders seam from the composition root (single-instance rule).
  final OrdersRepository repository;

  /// Test hook; null creates the real view model.
  final OrderTrackingViewModel? viewModel;

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  late final OrderTrackingViewModel _viewModel;
  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        OrderTrackingViewModel(repository: widget.repository);
    _viewModel.load();
  }

  @override
  void dispose() {
    // dispose only self-created view models, never injected ones
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;
    // the whole scaffold listens: the app-bar title needs the order id
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Scaffold(
        appBar: AppAppBar(
          title: _viewModel.detail == null
              ? l10n.ordersTitle
              : l10n.trackingTitle(_viewModel.detail!.displayId),
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
              child: AppButton(
                label: l10n.helpLabel,
                kind: AppButtonKind.secondary,
                // support channel wiring lands with the backend
                onPressed: null,
              ),
            ),
          ],
        ),
        body: Builder(
          builder: (context) {
            final detail = _viewModel.detail;
            if (_viewModel.failed) {
              return AppErrorState(
                message: l10n.loadError,
                onRetry: _viewModel.retry,
              );
            }
            if (detail == null) {
              return const Center(child: AppSpinner());
            }
            final selected = detail.parts[_viewModel.selectedPart];
            return AppContentWidth(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Text(
                    trackingStepLabel(l10n, detail.overallStep),
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.activeOrderMeta(
                      AppNumberFormat.integer(detail.vendorCount, languageCode),
                      AppNumberFormat.integer(detail.itemCount, languageCode),
                      l10n.moneyAmount(
                        AppNumberFormat.egpFromPiasters(
                          detail.totalPiasters,
                          languageCode,
                        ),
                        l10n.currencyEgp,
                      ),
                    ),
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.estimatedTimeLabel,
                            style: textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          detail.eta(languageCode),
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final part in detail.parts) ...[
                    TrackingPartCard(part: part),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (detail.parts.length > 1) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        for (var i = 0; i < detail.parts.length; i++) ...[
                          AppChip(
                            label: detail.parts[i].vendorName(languageCode),
                            selected: i == _viewModel.selectedPart,
                            onSelected: (_) => _viewModel.selectPart(i),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  PartTimeline(part: selected),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.itemsAndTotal,
                            style: textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          l10n.moneyAmount(
                            AppNumberFormat.egpFromPiasters(
                              detail.totalPiasters,
                              languageCode,
                            ),
                            l10n.currencyEgp,
                          ),
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const Icon(
                          Icons.chevron_right,
                          size: AppIconSize.meta,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.cancelOrder,
                          style: textTheme.titleSmall?.copyWith(
                            color: detail.cancelAvailable
                                ? AppColors.error
                                : AppColors.textSecondary,
                          ),
                        ),
                        if (!detail.cancelAvailable) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            l10n.cancelUnavailable,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: l10n.needHelpWhatsApp,
                    kind: AppButtonKind.secondary,
                    // support channel wiring lands with the backend
                    onPressed: null,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
