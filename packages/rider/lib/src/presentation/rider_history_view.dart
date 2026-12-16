import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_history.dart';
import 'rider_history_view_model.dart';
import 'rider_skeleton.dart';

/// The History tab: the deliveries this rider has finished, newest first, as
/// records. Each line is the order he carried, when it ended and how it ended.
///
/// No amount is drawn here. The money tab answers what a delivery was worth,
/// and the ledger's rows are per part for cash and per order for the earning,
/// so a figure here would be either a different sum from the one he sees there
/// or the same fact in a second place.
class RiderHistoryView extends StatefulWidget {
  const RiderHistoryView({
    required this.history,
    this.refreshToken = 0,
    super.key,
  });

  final RiderHistoryRepository history;

  /// Bumped by the home when this tab becomes visible, so the list re-reads
  /// rather than showing what was on screen before the last delivery landed.
  final int refreshToken;

  @override
  State<RiderHistoryView> createState() => _RiderHistoryViewState();
}

class _RiderHistoryViewState extends State<RiderHistoryView> {
  late final RiderHistoryViewModel _viewModel = RiderHistoryViewModel(
    history: widget.history,
  );

  @override
  void initState() {
    super.initState();
    _viewModel.load();
  }

  @override
  void didUpdateWidget(covariant RiderHistoryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Widget _ready(RiderLocalizations l10n, String locale) {
    final vm = _viewModel;
    final text = Theme.of(context).textTheme;
    final hasFooter = vm.rows.isNotEmpty && (vm.hasMore || vm.moreFailed);
    return AppRefreshIndicator(
      onRefresh: vm.load,
      semanticsLabel: l10n.riderDoneTabHistory,
      child: AppContentWidth(
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (vm.stale)
              SliverPadding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: AppStaleBanner(message: l10n.riderStaleNotice),
                ),
              ),
            if (vm.rows.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.md),
                sliver: SliverToBoxAdapter(
                  child: AppEmptyState(title: l10n.riderHistoryEmpty),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  0,
                ),
                sliver: SliverList.builder(
                  itemCount: vm.rows.length,
                  itemBuilder: (context, index) =>
                      _HistoryRow(entry: vm.rows[index], locale: locale),
                ),
              ),
            if (hasFooter)
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.md),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      if (vm.hasMore)
                        AppButton(
                          label: l10n.riderDoneOlder,
                          kind: AppButtonKind.secondary,
                          loading: vm.loadingMore,
                          onPressed: vm.loadMore,
                        ),
                      if (vm.moreFailed)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            l10n.riderDoneMoreFailed,
                            style: text.bodyMedium?.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => switch (_viewModel.status) {
        RiderHistoryStatus.error => AppEmptyState(
          art: AppStateArt.error,
          title: l10n.riderDoneError,
          actionLabel: l10n.riderDoneRetry,
          onAction: _viewModel.retry,
          primaryAction: true,
        ),
        RiderHistoryStatus.loading => const RiderSkeleton(firstLines: 4),
        RiderHistoryStatus.ready => _ready(l10n, locale),
      },
    );
  }
}

/// One record: how it ended, which order it was, and when it ended. The icon
/// carries the same fact as the word, so the row reads without colour.
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry, required this.locale});

  final RiderHistoryEntry entry;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final (icon, status) = switch (entry.status) {
      'delivered' => (Icons.check_circle_outline_rounded, l10n.riderStatusDelivered),
      'cancelled' => (Icons.cancel_outlined, l10n.riderStatusCancelled),
      'rejected' => (Icons.block_rounded, l10n.riderStatusRejected),
      'refused' => (Icons.block_rounded, l10n.riderStatusRefused),
      _ => (Icons.history_rounded, l10n.riderStatusOther),
    };
    final when = entry.at;
    final sub = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.primaryAction),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: AppIconSize.meta,
              // a refused bag ended badly for the customer, so the icon says so
              // rather than reading as one more finished job
              color: entry.status == 'refused'
                  ? scheme.error
                  : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.orderCode ?? status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge,
                  ),
                  if (when != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      l10n.riderDoneWhen(
                        AppDateFormat.dayMonth(when, locale),
                        AppDateFormat.time(
                          when,
                          locale,
                        ).replaceAll(' ', '\u00A0'),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: sub,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(status, style: sub),
          ],
        ),
      ),
    );
  }
}
