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
    this.reloadToken = 0,
    this.freshFor = AppDuration.moneyFresh,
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

  /// Bumped when something could have moved the balance: a delivery finished,
  /// a hand-in recorded. Always re-reads, where [refreshToken] may reuse a read
  /// younger than [freshFor].
  final int reloadToken;

  /// How old the figures may be before entering the tab reads them again.
  final Duration freshFor;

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
    freshFor: widget.freshFor,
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
    // shown again: reuse what is on screen if it is still fresh
    if (widget.refreshToken != oldWidget.refreshToken) {
      _viewModel.loadIfStale();
    }
    // something moved the money: read it, whatever its age
    if (widget.reloadToken != oldWidget.reloadToken) _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// One row of the ledger, with the day it belongs to above it when the day
  /// changes. The date line travels with the row instead of being a list item
  /// of its own, so the list needs no index map and nothing here is computed
  /// over the whole history: the cost of a rebuild is the rows on screen.
  Widget _entry(int index, String locale) {
    final rows = _viewModel.entries;
    final row = rows[index];
    // The day a line sits under is the day it is dated by, so a line can never
    // print a time that belongs to another day's header.
    final at = row.displayAt;
    final day = at == null ? null : DateTime(at.year, at.month, at.day);
    final previous = index == 0 ? null : rows[index - 1].displayAt;
    final previousDay = previous == null
        ? null
        : DateTime(previous.year, previous.month, previous.day);
    final startsDay = day != null && day != previousDay;
    final text = Theme.of(context).textTheme;
    return Column(
      key: ValueKey(row.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (startsDay)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              AppDateFormat.dayMonth(day, locale),
              style: text.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        // A hairline between two lines of the same day. The three column words
        // sit above each line's own figures, and without a divider the words of
        // one line read as the tail of the line above it.
        if (!startsDay && index > 0) const Divider(height: AppSize.hairline),
        RiderLedgerTile(row: row, locale: locale),
      ],
    );
  }

  /// The three column words, once, above the list.
  ///
  /// They used to be repeated inside every row, which cost a line of height per
  /// row - at Arabic 1.3 only two and a half rows fit a 568-point screen - and
  /// left a blank heading over a hand-in, which read as a missing cell. The
  /// words sit over the columns they name: the leading box is the width a row
  /// spends on its icon, and the three columns are the row's own.
  Widget _columnHeadings(RiderLocalizations l10n) {
    final text = Theme.of(context).textTheme;
    final style = text.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    Widget cell(String word) => Expanded(
      child: Text(
        word,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
    return Row(
      children: [
        const SizedBox(width: AppIconSize.meta + AppSpacing.sm),
        cell(l10n.riderDoneColCollected),
        const SizedBox(width: AppSpacing.sm),
        cell(l10n.riderDoneColEarned),
        const SizedBox(width: AppSpacing.sm),
        cell(l10n.riderDoneColOwes),
      ],
    );
  }

  /// One line of [bodySmall] at the phone's own text scale, plus the space
  /// above and below it. A pinned sliver is given a fixed extent, so the
  /// heading's height has to be measured here rather than left to the row.
  double _headingExtent(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: 'X',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    return painter.height + AppSpacing.sm + AppSpacing.xs;
  }

  Widget _ready(RiderLocalizations l10n, String locale) {
    final vm = _viewModel;
    final text = Theme.of(context).textTheme;
    final hasFooter = vm.rows.isNotEmpty && (vm.hasMore || vm.moreFailed);
    return AppRefreshIndicator(
      // a pull is a request for the current figures, never a cached answer
      onRefresh: vm.load,
      semanticsLabel: l10n.riderDoneTabDone,
      child: AppContentWidth(
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  children: [
                    if (vm.stale) ...[
                      AppStaleBanner(message: l10n.riderStaleNotice),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    RiderNetHeader(
                      balancePiasters: vm.statement!.balancePiasters,
                      locale: locale,
                      onCallSupport:
                          widget.onCallSupport ?? _viewModel.callSupport,
                    ),
                    if (vm.rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.lg),
                        child: AppEmptyState(title: l10n.riderDoneEmpty),
                      ),
                  ],
                ),
              ),
            ),
            // one heading row for the three columns, then the rows without a
            // word in them. It is pinned: the words are the only thing that says
            // which column is which, so a rider six rows down must not have to
            // scroll back up to read them.
            if (vm.rows.isNotEmpty)
              SliverPersistentHeader(
                pinned: true,
                delegate: _ColumnHeadingBar(
                  child: _columnHeadings(l10n),
                  extent: _headingExtent(context),
                  color: Theme.of(context).scaffoldBackgroundColor,
                ),
              ),
            // the rows are built as they are scrolled to, so a rider with a
            // year of history pays for the screenful he is looking at
            if (vm.rows.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                sliver: SliverList.builder(
                  itemCount: vm.entries.length,
                  itemBuilder: (context, index) => _entry(index, locale),
                ),
              ),
            if (hasFooter)
              SliverPadding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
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

/// The column words, held at the top of the list while it scrolls. It paints the
/// screen's own background, so a day line or a row passing under it is covered
/// instead of showing through.
class _ColumnHeadingBar extends SliverPersistentHeaderDelegate {
  _ColumnHeadingBar({
    required this.child,
    required this.extent,
    required this.color,
  });

  final Widget child;
  final double extent;
  final Color color;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      ColoredBox(
        color: color,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: child,
        ),
      );

  @override
  bool shouldRebuild(covariant _ColumnHeadingBar old) =>
      old.extent != extent || old.color != color || old.child != child;
}
