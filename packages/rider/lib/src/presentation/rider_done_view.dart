import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';
import '../domain/rider_statement.dart';
import 'rider_done_view_model.dart';
import 'rider_ledger_tile.dart';
import 'rider_net_header.dart';
import 'rider_skeleton.dart';

/// The Done tab of the rider home: what is between him and the company, and the
/// ledger under it, grouped by day. The only figure is `balance`; there is no
/// earnings total, no cash figure and no period, because the statement has no
/// window argument and the plan cut those figures on purpose (spec 8, 10).
///
/// Grouping uses the phone's calendar day. The app carries no time zone
/// database (no `timezone` package, and the tech stack does not allow one
/// without Ali), so pinning Africa/Cairo by hand would be a fixed offset that
/// is an hour wrong through Egypt's daylight saving, at exactly the hour a
/// delivery lands. A rider in Egypt on an Egyptian phone gets the Cairo day
/// from the OS. The clean fix is the server sending the Cairo wall clock beside
/// `created_at`, the way it already does for a vendor's opening time.
class RiderDoneView extends StatefulWidget {
  const RiderDoneView({
    required this.statements,
    this.services,
    this.onCallSupport,
    this.refreshToken = 0,
    super.key,
  });

  final RiderStatementRepository statements;

  /// The account seam, for the support number the settle line dials.
  final RiderAccountServices? services;

  /// Bumped by the home when this tab becomes visible or the app resumes. The
  /// balance changes the moment a delivery lands, and the tab keeps its state
  /// across a switch, so without this a rider would read the figure from before
  /// the delivery with no stale marker, because nothing had tried to refresh.
  final int refreshToken;

  /// Dial support; null hides the settle line, so the screen never offers a tap
  /// that does nothing.
  final VoidCallback? onCallSupport;

  @override
  State<RiderDoneView> createState() => _RiderDoneViewState();
}

class _RiderDoneViewState extends State<RiderDoneView> {
  late final RiderDoneViewModel _viewModel = RiderDoneViewModel(
    statements: widget.statements,
    services: widget.services,
  );

  @override
  void initState() {
    super.initState();
    _viewModel.load();
  }

  @override
  void didUpdateWidget(covariant RiderDoneView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // a reload keeps what is on screen and marks it stale if it fails, so
    // coming back to the tab never blanks it
    if (widget.refreshToken != oldWidget.refreshToken) _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// The rows, newest first, with a date line whenever the day changes. No
  /// per-day total and no delivery count: neither is a number the server sends.
  List<Widget> _days(String locale) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final children = <Widget>[];
    DateTime? day;
    for (final row in _viewModel.rows) {
      final at = row.createdAt;
      final rowDay = at == null ? null : DateTime(at.year, at.month, at.day);
      if (rowDay != null && rowDay != day) {
        day = rowDay;
        children.add(
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              AppDateFormat.dayMonth(rowDay, locale),
              style: text.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        );
      }
      children.add(RiderLedgerTile(row: row, locale: locale));
    }
    return children;
  }

  Widget _ready(RiderLocalizations l10n, String locale) {
    final vm = _viewModel;
    final text = Theme.of(context).textTheme;
    return AppRefreshIndicator(
      onRefresh: vm.load,
      semanticsLabel: l10n.riderDoneTabDone,
      child: AppContentWidth(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md + 1),
          children: [
            if (vm.stale) ...[
              AppStaleBanner(message: l10n.riderStaleNotice),
              const SizedBox(height: AppSpacing.md),
            ],
            RiderNetHeader(
              balancePiasters: vm.statement!.balancePiasters,
              locale: locale,
              onCallSupport: widget.onCallSupport ?? _viewModel.callSupport,
            ),
            if (vm.rows.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.lg),
                child: AppEmptyState(title: l10n.riderDoneEmpty),
              )
            else ...[
              ..._days(locale),
              if (vm.hasMore)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: AppButton(
                    label: l10n.riderDoneOlder,
                    kind: AppButtonKind.secondary,
                    loading: vm.loadingMore,
                    onPressed: vm.loadMore,
                  ),
                ),
              if (vm.moreFailed)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    l10n.riderDoneMoreFailed,
                    style: text.bodyMedium?.copyWith(color: AppColors.error),
                  ),
                ),
            ],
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
        // one error state, because balance and rows arrive in one call: the
        // server cannot fail one and succeed the other
        RiderDoneStatus.error => AppEmptyState(
          art: AppStateArt.error,
          title: l10n.riderDoneError,
          actionLabel: l10n.riderDoneRetry,
          onAction: _viewModel.retry,
          primaryAction: true,
        ),
        RiderDoneStatus.loading => const RiderSkeleton(firstLines: 4),
        RiderDoneStatus.ready => _ready(l10n, locale),
      },
    );
  }
}
