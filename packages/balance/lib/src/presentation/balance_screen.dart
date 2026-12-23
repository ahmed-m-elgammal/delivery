import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/balance_localizations.dart';
import '../domain/balance_repository.dart';
import '../domain/balance_revision.dart';
import '../domain/balance_statement.dart';
import 'balance_view_model.dart';
import 'widgets/balance_entry_tile.dart';
import 'widgets/balance_summary_card.dart';
import 'widgets/withdraw_sheet.dart';

/// The customer's refund balance: what he has, what it is made of, and the way
/// back out to his wallet. It is the profile screen's destination, and the
/// screen a refund notification opens, with the withdraw button on top rather
/// than somewhere below the fold.
class BalanceScreen extends StatefulWidget {
  const BalanceScreen({required this.repository, this.viewModel, super.key});

  final BalanceRepository repository;

  /// Test hook; null creates the real view model.
  final BalanceViewModel? viewModel;

  @override
  State<BalanceScreen> createState() => _BalanceScreenState();
}

class _BalanceScreenState extends State<BalanceScreen> {
  late final BalanceViewModel _viewModel;
  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ?? BalanceViewModel(repository: widget.repository);
    _viewModel.addListener(_onChanged);
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    if (_ownsViewModel) _viewModel.dispose();
    // whatever happened here - a request, a re-read - the row behind this
    // screen shows a number that may have moved
    balanceChanged();
    super.dispose();
  }

  void _onChanged() {
    final failure = _viewModel.requestFailure;
    if (failure == null || !mounted) return;
    _viewModel.clearRequestFailure();
    AppSnackBar.show(context, _failureLine(failure), isError: true);
  }

  String _failureLine(WithdrawalFailure failure) {
    final l10n = BalanceLocalizations.of(context);
    return switch (failure) {
      WithdrawalFailure.tooMuch => l10n.withdrawTooMuch,
      WithdrawalFailure.badNumber => l10n.withdrawBadNumber,
      WithdrawalFailure.failed => l10n.withdrawFailed,
    };
  }

  Future<void> _openWithdraw() async {
    final l10n = BalanceLocalizations.of(context);
    final requested = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => WithdrawSheet(
        balancePiasters: _viewModel.balancePiasters,
        failure: _viewModel.requestFailure,
        onSubmit: _viewModel.request,
      ),
    );
    if ((requested ?? false) && mounted) {
      AppSnackBar.show(context, l10n.withdrawDone);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = BalanceLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.neutralBackground,
      appBar: AppAppBar(title: l10n.balanceTitle),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          if (_viewModel.failed) {
            return AppErrorState(
              message: l10n.balanceLoadError,
              onRetry: _viewModel.load,
            );
          }
          if (_viewModel.loading) return const Center(child: AppSpinner());
          final statement = _viewModel.statement;
          if (statement == null) {
            return AppErrorState(
              message: l10n.balanceLoadError,
              onRetry: _viewModel.load,
            );
          }
          final open = _viewModel.openWithdrawal;
          return AppContentWidth(
            // a number that changed elsewhere (a refund landing, a checkout
            // spending it) has to be reachable without leaving the screen
            child: AppRefreshIndicator(
              onRefresh: _viewModel.refresh,
              child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (_viewModel.stale) ...[
                  AppStaleBanner(message: l10n.balanceStale),
                  const SizedBox(height: AppSpacing.md),
                ],
                BalanceSummaryCard(
                  balancePiasters: statement.balancePiasters,
                  onWithdraw: statement.balancePiasters > 0 ? _openWithdraw : null,
                ),
                if (open != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    color: AppColors.primarySoft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.pendingTitle, style: theme.titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          l10n.pendingBody(
                            l10n.moneyAmount(
                              AppNumberFormat.egpFromPiasters(
                                open.amountPiasters,
                                language,
                              ),
                              l10n.currencyLabel,
                            ),
                            AppDateFormat.dayMonth(open.requestedAt, language),
                            open.destination,
                          ),
                          style: theme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                if (statement.isEmpty)
                  AppEmptyState(
                    title: l10n.balanceEmptyTitle,
                    message: l10n.balanceEmptyBody,
                  )
                else
                  ...statement.rows.map(
                    (entry) => BalanceEntryTile(
                      key: ValueKey(entry.id),
                      entry: entry,
                      sent: _viewModel.withdrawalSent(entry.withdrawalId),
                    ),
                  ),
              ],
              ),
            ),
          );
        },
      ),
    );
  }
}
